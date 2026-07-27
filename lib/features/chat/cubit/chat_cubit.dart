import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/services/audio_recorder_service.dart';
import 'package:chat_app/core/services/local_media_store.dart';
import 'package:chat_app/core/services/media_picker_service.dart';
import 'package:chat_app/core/services/storage_service.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/ui/widgets/attachment_menu_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

part 'chat_state.dart';

class ChatCubit extends Cubit<ChatState> {
  ChatCubit({required this.roomId}) : super(const ChatState()) {
    _init();
  }

  final String roomId;
  static const _uuid = Uuid();

  late final String _myUserId;
  StreamSubscription<List<Map<String, dynamic>>>? _messagesSub;
  StreamSubscription<List<Map<String, dynamic>>>? _participantsSub;
  Timer? _recordingTicker;

  List<Message> _serverMessages = [];

  /// Messages this device is sending (or failed to send) that either
  /// aren't in [_serverMessages] yet, or are shown with a locally-known
  /// path while the network catches up.
  final Map<String, Message> _pendingMessages = {};
  final Map<String, double> _uploadProgress = {};

  DateTime? _otherLastReadAt;

  void _init() {
    _myUserId = myUserId;

    _messagesSub = supabase.from('messages').stream(primaryKey: ['id']).eq('room_id', roomId).order('created_at').listen((rows) {
      _serverMessages = rows.map((row) => Message.fromMap(map: row, myUserId: _myUserId)).toList();
      _pendingMessages.removeWhere((id, _) => _serverMessages.any((m) => m.id == id));
      _emit();
      _markAsRead();
    }, onError: (error, _) => emit(state.copyWith(status: ChatStatus.error, errorMessage: error.toString())));

    _participantsSub = supabase.from('room_participants').stream(primaryKey: ['room_id', 'profile_id']).eq('room_id', roomId).listen((rows) {
      for (final row in rows) {
        if (row['profile_id'] != _myUserId && row['last_read_at'] != null) {
          _otherLastReadAt = DateTime.parse(row['last_read_at'] as String).toLocal();
        }
      }
      _emit();
    });

    _markAsRead();
  }

  /// Recomputes the message-list part of [state] and emits, preserving
  /// whatever the current voice-recording fields are (recording is
  /// orthogonal to the message list, so it must not be reset here).
  void _emit() {
    final combined = <Message>[..._serverMessages];
    for (final pending in _pendingMessages.values) {
      if (!combined.any((m) => m.id == pending.id)) combined.add(pending);
    }
    combined.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    emit(
      state.copyWith(
        status: combined.isEmpty ? ChatStatus.empty : ChatStatus.loaded,
        messages: combined,
        otherLastReadAt: _otherLastReadAt,
        uploadProgress: Map.of(_uploadProgress),
      ),
    );
  }

  Future<void> _markAsRead() async {
    try {
      await supabase
          .from('room_participants')
          .update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('room_id', roomId)
          .eq('profile_id', _myUserId);
    } catch (e) {
      dev.log(name: 'ChatCubit._markAsRead', 'marking as read error is: $e');
    }
  }

  Future<void> sendTextMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final id = _uuid.v4();
    final message = Message(id: id, roomId: roomId, profileId: _myUserId, content: trimmed, createdAt: DateTime.now(), isMine: true);
    _pendingMessages[id] = message;
    _emit();

    try {
      await supabase.from('messages').insert(message.toMap());
    } catch (_) {
      _pendingMessages[id] = message.copyWith(sendStatus: MessageSendStatus.failed);
      _emit();
    }
  }

  Future<void> sendAttachment(AttachResult result) => sendMediaMessage(media: result.media, type: result.type);

  Future<void> sendMediaMessage({required PickedMedia media, required MessageType type, String? caption}) async {
    final id = _uuid.v4();
    final fileName = _sanitizeFileName(media.fileName);

    File? localFile;
    String? localFilePath;

    if (media.file != null) {
      try {
        localFile = await LocalMediaStore.instance.saveOutgoing(messageId: id, sourcePath: media.file!.path, fileName: fileName, type: type);
        localFilePath = localFile.path;
      } catch (_) {
        localFile = media.file;
        localFilePath = media.file!.path;
      }
    }
    // On web there's no LocalMediaStore/filesystem path to fall back to —
    // localFilePath stays null and the UI should render from `media.bytes`
    // (e.g. via Image.memory) until the upload completes.

    File? localThumb;
    if (media.thumbnailFile != null) {
      try {
        localThumb = await LocalMediaStore.instance.saveOutgoing(
          messageId: id,
          sourcePath: media.thumbnailFile!.path,
          fileName: 'thumb_$fileName.jpg',
          type: type,
        );
      } catch (e) {
        dev.log(name: 'ChatCubit.sendMediaMessage', 'saving thumbnail failed: $e');
      }
    }

    final trimmedCaption = caption?.trim();
    var message = Message(
      id: id,
      roomId: roomId,
      profileId: _myUserId,
      content: (trimmedCaption == null || trimmedCaption.isEmpty) ? null : trimmedCaption,
      createdAt: DateTime.now(),
      isMine: true,
      type: type,
      fileName: fileName,
      fileSize: media.fileSize,
      mimeType: media.mimeType,
      durationSeconds: media.durationSeconds,
      width: media.width,
      height: media.height,
      sendStatus: MessageSendStatus.uploading,
      localFilePath: localFilePath,
      localThumbnailPath: localThumb?.path,
    );
    _pendingMessages[id] = message;
    _uploadProgress[id] = 0;
    _emit();

    try {
      final mediaPath = await StorageService.instance.uploadChatMedia(
        roomId: roomId,
        messageId: id,
        fileName: fileName,
        file: localFile ?? media.file,
        bytes: (localFile == null && media.file == null) ? media.bytes : null,
        onProgress: (progress) {
          _uploadProgress[id] = progress;
          _emit();
        },
      );
      String? thumbPath;
      if (localThumb != null) {
        thumbPath = await StorageService.instance.uploadChatMedia(roomId: roomId, messageId: id, fileName: 'thumb_$fileName.jpg', file: localThumb);
      }
      message = message.copyWith(mediaPath: mediaPath, mediaThumbnailPath: thumbPath, sendStatus: MessageSendStatus.sent);
      _pendingMessages[id] = message;
      _uploadProgress.remove(id);
      _emit();
      await supabase.from('messages').insert(message.toMap());
    } catch (_) {
      _uploadProgress.remove(id);
      _pendingMessages[id] = message.copyWith(sendStatus: MessageSendStatus.failed);
      _emit();
    }
  }

  // ---------------------------------------------------------------------
  // Voice recording — owns everything ChatInputBar used to manage with
  // setState (recording flag, cancel-drag flag, elapsed timer). The widget
  // only reads `state.isRecording` / `state.isCancelling` /
  // `state.recordingElapsedSeconds` and calls these methods; it holds no
  // recording state of its own any more.
  // ---------------------------------------------------------------------

  Future<void> startRecording() async {
    // Guard against double-start: Flutter's gesture arena can classify a
    // second tap (made while already recording) as either a tap or a long
    // press depending on dwell time. Both paths funnel into this method,
    // so without this guard a long-press classification would restart the
    // in-progress recording (new file/blob, elapsed reset to 0) instead of
    // being a no-op — which is what previously caused "tapping the mic
    // while recording restarts it and nothing gets sent".
    if (state.isRecording) return;

    final started = await AudioRecorderService.instance.start();
    if (!started) {
      emit(state.copyWith(recordingError: 'Microphone permission is required to record a voice message'));
      return;
    }
    emit(state.copyWith(isRecording: true, isCancelling: false, recordingElapsedSeconds: 0));
    _recordingTicker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      emit(state.copyWith(recordingElapsedSeconds: AudioRecorderService.instance.elapsed.inSeconds));
    });
  }

  void updateRecordingCancelDrag(double dx) {
    if (!state.isRecording) return;
    final shouldCancel = dx < -80;
    if (shouldCancel != state.isCancelling) emit(state.copyWith(isCancelling: shouldCancel));
  }

  Future<void> finishRecording({required bool cancel}) async {
    if (!state.isRecording) return;
    _recordingTicker?.cancel();
    final shouldCancel = cancel || state.isCancelling;
    debugPrint('shouldCancel: $shouldCancel recording: ${state.isCancelling} == $cancel');
    final elapsedSeconds = state.recordingElapsedSeconds;
    emit(state.copyWith(isRecording: false, isCancelling: false));

    if (shouldCancel) {
      await AudioRecorderService.instance.cancel();
      return;
    }

    final recording = await AudioRecorderService.instance.stop();
    if (recording == null) return;

    final media = PickedMedia(
      file: recording.file,
      bytes: recording.file == null ? recording.bytes : null,
      fileName: 'voice_${DateTime.now().millisecondsSinceEpoch}.${recording.extension}',
      fileSize: recording.bytes.length,
      mimeType: recording.extension == 'webm' ? 'audio/webm' : 'audio/m4a',
      durationSeconds: elapsedSeconds < 1 ? 1 : elapsedSeconds,
    );
    await sendMediaMessage(media: media, type: MessageType.voice);
  }

  void clearRecordingError() {
    if (state.recordingError == null) return;
    emit(state.copyWith(clearRecordingError: true));
  }

  Future<void> retrySend(String messageId) async {
    final pending = _pendingMessages[messageId];
    if (pending == null) return;

    if (pending.type == MessageType.text) {
      _pendingMessages[messageId] = pending.copyWith(sendStatus: MessageSendStatus.sent);
      _emit();
      try {
        await supabase.from('messages').insert(pending.toMap());
      } catch (_) {
        _pendingMessages[messageId] = pending.copyWith(sendStatus: MessageSendStatus.failed);
        _emit();
      }
      return;
    }

    if (pending.localFilePath == null) return;
    _pendingMessages[messageId] = pending.copyWith(sendStatus: MessageSendStatus.uploading);
    _uploadProgress[messageId] = 0;
    _emit();

    try {
      final mediaPath = await StorageService.instance.uploadChatMedia(
        roomId: roomId,
        messageId: messageId,
        fileName: pending.fileName ?? 'file',
        file: File(pending.localFilePath!),
        onProgress: (progress) {
          _uploadProgress[messageId] = progress;
          _emit();
        },
      );
      final updated = pending.copyWith(mediaPath: mediaPath, sendStatus: MessageSendStatus.sent);
      _pendingMessages[messageId] = updated;
      _uploadProgress.remove(messageId);
      _emit();
      await supabase.from('messages').insert(updated.toMap());
    } catch (e) {
      dev.log(name: 'ChatCubit.retrySend', 'retrySend in failed: $e');

      _uploadProgress.remove(messageId);
      _pendingMessages[messageId] = pending.copyWith(sendStatus: MessageSendStatus.failed);
      _emit();
    }
  }

  void discardFailedMessage(String messageId) {
    _pendingMessages.remove(messageId);
    _uploadProgress.remove(messageId);
    _emit();
  }

  Future<void> deleteMessage(Message message) async {
    try {
      await supabase.from('messages').delete().eq('id', message.id);
      final paths = [if (message.mediaPath != null) message.mediaPath!, if (message.mediaThumbnailPath != null) message.mediaThumbnailPath!];
      if (paths.isNotEmpty) {
        await StorageService.instance.deleteChatMedia(paths);
      }
    } catch (e) {
      dev.log(name: 'ChatCubit.deleteMessage', 'deleteMessage in failed: $e');
    }
  }

  String _sanitizeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[/\\]'), '_').trim();
    return cleaned.isEmpty ? 'file' : cleaned;
  }

  @override
  Future<void> close() {
    _messagesSub?.cancel();
    _participantsSub?.cancel();
    _recordingTicker?.cancel();
    return super.close();
  }
}
