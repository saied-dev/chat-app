import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:chat_app/core/services/media_cache_manager.dart';
import 'package:chat_app/core/services/media_fetch_controller.dart';
import 'package:chat_app/core/utils/file_utils.dart';
import 'package:chat_app/core/widgets/media_progress_ring.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/ui/widgets/message_meta_row.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'chat_bubble_container.dart';

class VoiceMessageBubble extends StatefulWidget {
  const VoiceMessageBubble({required this.message, required this.isRead, super.key, this.onRetry, this.uploadProgress, this.onCancel});

  final Message message;
  final bool isRead;
  final VoidCallback? onRetry;
  final double? uploadProgress;
  final VoidCallback? onCancel;

  @override
  State<VoiceMessageBubble> createState() => _VoiceMessageBubbleState();
}

class _VoiceMessageBubbleState extends State<VoiceMessageBubble> {
  MediaFetchController? _controller;
  final AudioPlayer _player = AudioPlayer();
  bool _prepared = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<PlayerState>? _playerStateSub;

  bool get _hasLocalOriginal => widget.message.localFilePath != null;

  @override
  void initState() {
    super.initState();
    _duration = Duration(seconds: widget.message.durationSeconds ?? 0);
    _maybeCreateController();

    _positionSub = _player.positionStream.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _playerStateSub = _player.playerStateStream.listen((s) {
      if (!mounted) return;
      setState(() {});
      if (s.processingState == ProcessingState.completed) {
        _player.pause();
        _player.seek(Duration.zero);
      }
    });
  }

  @override
  void didUpdateWidget(covariant VoiceMessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.message.mediaPath != widget.message.mediaPath) {
      _controller?.removeListener(_onControllerUpdate);
      _controller?.dispose();
      _controller = null;
      _maybeCreateController();
    }
  }

  void _maybeCreateController() {
    if (_controller != null || _hasLocalOriginal || widget.message.mediaPath == null) return;
    _controller = MediaFetchController(
      messageId: widget.message.id,
      storagePath: widget.message.mediaPath!,
      fileName: widget.message.fileName ?? 'voice.m4a',
      type: MessageType.voice,
      cacheManager: ChatVoiceCacheManager(),
    )..addListener(_onControllerUpdate);
    _controller!.ensureLocal(auto: true);
  }

  void _onControllerUpdate() => setState(() {});

  File? get _audioFile {
    if (kIsWeb) return null;
    if (_hasLocalOriginal) return File(widget.message.localFilePath!);
    return _controller?.file;
  }

  String? get _audioUrl => kIsWeb ? _controller?.url : null;

  Future<void> _togglePlay() async {
    if (!_prepared) {
      Duration? duration;
      if (kIsWeb) {
        final url = _audioUrl;
        if (url == null) return;
        duration = await _player.setUrl(url);
      } else {
        final file = _audioFile;
        if (file == null) return;
        duration = await _player.setFilePath(file.path);
      }
      _prepared = true;
      if (duration != null && mounted) setState(() => _duration = duration!);
    }
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerUpdate);
    _positionSub?.cancel();
    _playerStateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    final isMine = message.isMine;
    final accent = isMine ? Colors.white : Theme.of(context).colorScheme.primary;

    MediaTransferPhase phase;
    double progress;
    if (_hasLocalOriginal) {
      if (message.sendStatus == MessageSendStatus.uploading) {
        phase = MediaTransferPhase.transferring;
        progress = widget.uploadProgress ?? 0;
      } else {
        phase = MediaTransferPhase.ready;
        progress = 1;
      }
    } else if (_controller?.isReady ?? false) {
      phase = MediaTransferPhase.ready;
      progress = 1;
    } else if (_controller?.isLoading ?? false) {
      phase = MediaTransferPhase.transferring;
      progress = _controller?.progress ?? 0;
    } else {
      phase = MediaTransferPhase.notDownloaded;
      progress = 0;
    }

    final playedFraction = _duration.inMilliseconds == 0 ? 0.0 : (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
    final label = _position.inMilliseconds > 0
        ? FileUtils.formatDuration(_position.inSeconds)
        : FileUtils.formatDuration(_duration.inSeconds > 0 ? _duration.inSeconds : message.durationSeconds);

    return ChatBubbleContainer(
      isMine: isMine,
      child: SizedBox(
        width: 216,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: phase == MediaTransferPhase.ready
                      ? _togglePlay
                      : (phase == MediaTransferPhase.notDownloaded ? () => _controller?.start() : widget.onCancel?.call),
                  child: phase == MediaTransferPhase.ready
                      ? CircleAvatar(
                          radius: 18,
                          backgroundColor: accent.withValues(alpha: 0.16),
                          child: Icon(_player.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: accent, size: 22),
                        )
                      : MediaProgressRing(phase: phase, progress: progress, size: 36, dimBackground: false),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _Waveform(seed: message.id, progress: playedFraction, color: accent),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 46),
                  child: Text(label, style: TextStyle(fontSize: 11.5, color: isMine ? Colors.white.withValues(alpha: 0.85) : null)),
                ),
                MessageMetaRow(
                  time: message.createdAt,
                  isMine: isMine,
                  sendStatus: message.sendStatus,
                  isRead: widget.isRead,
                  onRetry: widget.onRetry,
                  light: isMine,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A decorative (non-analyzed) waveform, deterministically generated from
/// the message id so it stays stable across rebuilds — the same visual
/// language Telegram uses, without needing on-device audio analysis.
class _Waveform extends StatelessWidget {
  const _Waveform({required this.seed, required this.progress, required this.color});

  final String seed;
  final double progress;
  final Color color;

  List<double> _barHeights() {
    final random = Random(seed.hashCode);
    return List.generate(26, (_) => 0.28 + random.nextDouble() * 0.72);
  }

  @override
  Widget build(BuildContext context) {
    final heights = _barHeights();
    return SizedBox(
      height: 22,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final barWidth = max(1.5, (constraints.maxWidth / heights.length) * 0.5);
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(heights.length, (i) {
              final played = (i / heights.length) < progress;
              return Container(
                width: barWidth,
                height: 22 * heights[i],
                decoration: BoxDecoration(color: played ? color : color.withValues(alpha: 0.32), borderRadius: BorderRadius.circular(2)),
              );
            }),
          );
        },
      ),
    );
  }
}
