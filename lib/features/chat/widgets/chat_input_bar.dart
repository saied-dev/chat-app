import 'dart:async';
import 'dart:io';

import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/services/audio_recorder_service.dart';
import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/core/utils/file_utils.dart';
import 'package:flutter/material.dart';

import 'attachment_menu_sheet.dart';

class ChatInputBar extends StatefulWidget {
  const ChatInputBar({required this.onSendText, required this.onSendMedia, required this.onSendVoice, super.key});

  final void Function(String text) onSendText;
  final void Function(AttachResult result) onSendMedia;
  final void Function(File file, int durationSeconds) onSendVoice;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final _controller = TextEditingController();
  bool _hasText = false;
  bool _isRecording = false;
  bool _cancelling = false;
  Timer? _ticker;
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final has = _controller.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  void _send() {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    widget.onSendText(text);
    _controller.clear();
  }

  Future<void> _openAttachSheet() async {
    final result = await AttachmentMenuSheet.show(context);
    if (result != null) widget.onSendMedia(result);
  }

  Future<void> _startRecording() async {
    final started = await AudioRecorderService.instance.start();
    if (!started) {
      if (mounted) context.showErrorSnackBar(message: 'Microphone permission is required to record a voice message');
      return;
    }
    setState(() {
      _isRecording = true;
      _cancelling = false;
      _elapsed = Duration.zero;
    });
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      setState(() => _elapsed = AudioRecorderService.instance.elapsed);
    });
  }

  Future<void> _finishRecording({required bool cancel}) async {
    if (!_isRecording) return;
    _ticker?.cancel();
    final shouldCancel = cancel || _cancelling;
    final elapsedSeconds = _elapsed.inSeconds;
    setState(() {
      _isRecording = false;
      _cancelling = false;
    });
    if (shouldCancel) {
      await AudioRecorderService.instance.cancel();
      return;
    }
    final file = await AudioRecorderService.instance.stop();
    if (file != null) {
      widget.onSendVoice(file, elapsedSeconds < 1 ? 1 : elapsedSeconds);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(top: BorderSide(color: theme.colorScheme.outline)),
        ),
        child: _isRecording ? _recordingRow(theme) : _composerRow(theme),
      ),
    );
  }

  Widget _composerRow(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        IconButton(icon: const Icon(Icons.add_circle_outline_rounded), onPressed: _openAttachSheet, color: theme.colorScheme.primary),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 120),
            child: TextField(
              controller: _controller,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Message',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
        ),
        const SizedBox(width: 2),
        if (_hasText) IconButton(icon: const Icon(Icons.send_rounded), onPressed: _send, color: theme.colorScheme.primary) else GestureDetector(
                onLongPressStart: (_) => _startRecording(),
                onLongPressMoveUpdate: (details) {
                  final dx = details.offsetFromOrigin.dx;
                  final shouldCancel = dx < -80;
                  if (shouldCancel != _cancelling) setState(() => _cancelling = shouldCancel);
                },
                onLongPressEnd: (_) => _finishRecording(cancel: false),
                onLongPressCancel: () => _finishRecording(cancel: true),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(Icons.mic_none_rounded, color: theme.colorScheme.primary),
                ),
              ),
      ],
    );
  }

  Widget _recordingRow(ThemeData theme) {
    return Row(
      children: [
        const SizedBox(width: 10),
        const _PulsingDot(),
        const SizedBox(width: 10),
        Text(FileUtils.formatDuration(_elapsed.inSeconds), style: theme.textTheme.bodyMedium),
        const Spacer(),
        AnimatedOpacity(
          opacity: _cancelling ? 0.25 : 1,
          duration: const Duration(milliseconds: 150),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chevron_left_rounded, size: 20, color: theme.colorScheme.onSurface.withValues(alpha: 0.55)),
              Text('Slide to cancel', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.55))),
            ],
          ),
        ),
        const Spacer(),
        Icon(Icons.mic_rounded, color: _cancelling ? AppColors.danger : theme.colorScheme.primary),
        const SizedBox(width: 14),
      ],
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot();

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.3, end: 1).animate(_controller),
      child: const DecoratedBox(
        decoration: BoxDecoration(color: AppColors.danger, shape: BoxShape.circle),
        child: SizedBox(width: 10, height: 10),
      ),
    );
  }
}
