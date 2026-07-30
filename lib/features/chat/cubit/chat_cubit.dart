import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/local_db/app_database.dart';
import 'package:chat_app/core/local_db/message_mapper.dart';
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

/// Local-first: every read the UI does goes through [AppDatabase], and
/// every write (typed here or synced down from Supabase) lands there
/// first. `state.messages` is driven entirely by
/// [AppDatabase.watchMessages] — a reactive query — rather than a
/// hand-rolled in-memory map + manual re-emit, which is what left
/// bubbles stuck showing stale data until something unrelated forced a
/// full rebuild.
class ChatCubit extends Cubit<ChatState> {
  ChatCubit({required this.roomId, AppDatabase? db}) : _db = db ?? AppDatabase.instance, super(const ChatState()) {
    _init();
  }

  final String roomId;
  final AppDatabase _db;
  static const _uuid = Uuid();

  late final String _myUserId;
  StreamSubscription<List<LocalMessage>>? _localMessagesSub;
  StreamSubscription<List<Map<String, dynamic>>>? _remoteMessagesSub;
  StreamSubscription<List<Map<String, dynamic>>>? _participantsSub;
  Timer? _recordingTicker;

  final Map<String, double> _uploadProgress = {};
  DateTime? _otherLastReadAt;

  Future<void> _init() async {
    _myUserId = myUserId;
    await _db.ensureRoomStub(roomId);

    // Single source of truth for the UI. Drift's watch() emits the
    // current rows immediately on subscription (so anything cached from
    // a previous session shows up instantly, even before the network
    // catches up) and again on every future write to this table.
    _localMessagesSub = _db.watchMessages(roomId).listen((rows) {
      final messages = rows.map((row) => messageFromLocalRow(row, myUserId: _myUserId)).toList();
      emit(
        state.copyWith(
          status: messages.isEmpty ? ChatStatus.empty : ChatStatus.loaded,
          messages: messages,
          otherLastReadAt: _otherLastReadAt,
          uploadProgress: Map.of(_uploadProgress),
        ),
      );
    }, onError: (error, _) => emit(state.copyWith(status: ChatStatus.error, errorMessage: error.toString())));

    // Supabase realtime is now purely a *sync source* that keeps the
    // local DB current — the UI never reads from it directly. Rows are
    // upserted in; rows that vanish from a snapshot (and were already
    // confirmed `sent`) are treated as server-side deletes and dropped
    // locally too. See AppDatabase.reconcileSentMessages for why
    // `uploading`/`failed` rows are deliberately excluded from that
    // sweep — those are locally-owned and haven't reached the server yet.
    _remoteMessagesSub = supabase.from('messages').stream(primaryKey: ['id']).eq('room_id', roomId).order('created_at').listen((rows) async {
      final incoming = rows.map((row) => Message.fromMap(map: row, myUserId: _myUserId)).toList();
      await _db.upsertMessages(incoming.map((m) => m.toLocalCompanion()));
      await _db.reconcileSentMessages(roomId, incoming.map((m) => m.id).toSet());
      _markAsRead();
    }, onError: (error, _) => dev.log(name: 'ChatCubit._init', 'remote messages stream error: $error'));

    _participantsSub = supabase.from('room_participants').stream(primaryKey: ['room_id', 'profile_id']).eq('room_id', roomId).listen((rows) {
      for (final row in rows) {
        if (row['profile_id'] != _myUserId && row['last_read_at'] != null) {
          _otherLastReadAt = DateTime.parse(row['last_read_at'] as String).toLocal();
        }
      }
      emit(state.copyWith(otherLastReadAt: _otherLastReadAt));
    });

    _markAsRead();
  }

  /// Upload progress is deliberately kept out of the local DB — it's
  /// ephemeral UI state, not data worth persisting — so it's folded into
  /// the emitted state directly instead of going through a DB write.
  void _emitProgress() => emit(state.copyWith(uploadProgress: Map.of(_uploadProgress)));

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

    // Local-first: this write alone is what makes the bubble appear —
    // the watch stream in _init() picks it up immediately, no manual
    // emit needed.
    await _db.upsertMessage(message.toLocalCompanion());

    try {
      await supabase.from('messages').insert(message.toMap());
    } catch (_) {
      await _db.upsertMessage(message.copyWith(sendStatus: MessageSendStatus.failed).toLocalCompanion());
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

    // Local-first: store it before the upload even starts, so it renders
    // (from `localFilePath`/`media.bytes`) instantly.
    await _db.upsertMessage(message.toLocalCompanion());
    _uploadProgress[id] = 0;
    _emitProgress();

    try {
      final mediaPath = await StorageService.instance.uploadChatMedia(
        roomId: roomId,
        messageId: id,
        fileName: fileName,
        file: localFile ?? media.file,
        bytes: (localFile == null && media.file == null) ? media.bytes : null,
        onProgress: (progress) {
          _uploadProgress[id] = progress;
          _emitProgress();
        },
      );
      String? thumbPath;
      if (localThumb != null) {
        thumbPath = await StorageService.instance.uploadChatMedia(roomId: roomId, messageId: id, fileName: 'thumb_$fileName.jpg', file: localThumb);
      }

      message = message.copyWith(mediaPath: mediaPath, mediaThumbnailPath: thumbPath, sendStatus: MessageSendStatus.sent);
      _uploadProgress.remove(id);
      // Mark it sent locally straight away — the watch stream reflects
      // this immediately — rather than waiting on the insert (let alone
      // the realtime echo of that insert) to reflect the finished upload.
      // await _db.upsertMessage(message.toLocalCompanion());
      _emitProgress();

      await supabase.from('messages').insert(message.toMap());
    } catch (e) {
      dev.log(name: 'ChatCubit.sendMediaMessage', 'upload failed: $e');
      _uploadProgress.remove(id);
      await _db.upsertMessage(message.copyWith(sendStatus: MessageSendStatus.failed).toLocalCompanion());
      _emitProgress();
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

  /// Clears a one-shot recording error after the UI has shown it.
  void clearRecordingError() {
    if (state.recordingError == null) return;
    emit(state.copyWith(clearRecordingError: true));
  }

  /// Re-attempts sending a message that previously failed.
  Future<void> retrySend(String messageId) async {
    final row = await _db.getMessage(messageId);
    if (row == null) return;
    final pending = messageFromLocalRow(row, myUserId: _myUserId);

    if (pending.type == MessageType.text) {
      await _db.upsertMessage(pending.copyWith(sendStatus: MessageSendStatus.sent).toLocalCompanion());
      try {
        await supabase.from('messages').insert(pending.toMap());
      } catch (_) {
        await _db.upsertMessage(pending.copyWith(sendStatus: MessageSendStatus.failed).toLocalCompanion());
      }
      return;
    }

    if (pending.localFilePath == null) return;
    await _db.upsertMessage(pending.copyWith(sendStatus: MessageSendStatus.uploading).toLocalCompanion());
    _uploadProgress[messageId] = 0;
    _emitProgress();

    try {
      final mediaPath = await StorageService.instance.uploadChatMedia(
        roomId: roomId,
        messageId: messageId,
        fileName: pending.fileName ?? 'file',
        file: File(pending.localFilePath!),
        onProgress: (progress) {
          _uploadProgress[messageId] = progress;
          _emitProgress();
        },
      );
      final updated = pending.copyWith(mediaPath: mediaPath, sendStatus: MessageSendStatus.sent);
      _uploadProgress.remove(messageId);
      await _db.upsertMessage(updated.toLocalCompanion());
      _emitProgress();
      await supabase.from('messages').insert(updated.toMap());
    } catch (e) {
      dev.log(name: 'ChatCubit.retrySend', 'retrySend in failed: $e');
      _uploadProgress.remove(messageId);
      await _db.upsertMessage(pending.copyWith(sendStatus: MessageSendStatus.failed).toLocalCompanion());
      _emitProgress();
    }
  }

  /// Discards a failed / in-flight outgoing message without deleting
  /// anything from the server (nothing was ever persisted there).
  Future<void> discardFailedMessage(String messageId) async {
    await _db.deleteMessage(messageId);
    _uploadProgress.remove(messageId);
    _emitProgress();
  }

  Future<void> deleteMessage(Message message) async {
    try {
      await supabase.from('messages').delete().eq('id', message.id);
      await _db.deleteMessage(message.id);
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
    _localMessagesSub?.cancel();
    _remoteMessagesSub?.cancel();
    _participantsSub?.cancel();
    _recordingTicker?.cancel();
    return super.close();
  }
}
