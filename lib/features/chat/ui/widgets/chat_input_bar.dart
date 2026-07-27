import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/core/utils/file_utils.dart';
import 'package:chat_app/features/chat/cubit/chat_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'attachment_menu_sheet.dart';

class ChatInputBar extends StatefulWidget {
  const ChatInputBar({super.key});

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final _controller = TextEditingController();

  void _send(BuildContext context) {
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    context.read<ChatCubit>().sendTextMessage(text);
    _controller.clear();
  }

  Future<void> _openAttachSheet(BuildContext context) async {
    final result = await AttachmentMenuSheet.show(context);
    if (result != null && context.mounted) {
      context.read<ChatCubit>().sendAttachment(result);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocListener<ChatCubit, ChatState>(
      listenWhen: (previous, current) => previous.recordingError != current.recordingError,
      listener: (context, state) {
        final error = state.recordingError;
        if (error == null) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
        context.read<ChatCubit>().clearRecordingError();
      },
      child: BlocBuilder<ChatCubit, ChatState>(
        buildWhen: (previous, current) =>
            previous.isRecording != current.isRecording ||
            previous.isCancelling != current.isCancelling ||
            previous.recordingElapsedSeconds != current.recordingElapsedSeconds,
        builder: (context, state) {
          return SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(top: BorderSide(color: theme.colorScheme.outline)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (!state.isRecording)
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      onPressed: () => _openAttachSheet(context),
                      color: theme.colorScheme.primary,
                    ),
                  Expanded(child: state.isRecording ? _recordingInfo(theme, state) : _textField(theme)),
                  const SizedBox(width: 2),
                  _trailingControl(theme, state),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _textField(ThemeData theme) {
    return ConstrainedBox(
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
    );
  }

  Widget _recordingInfo(ThemeData theme, ChatState state) {
    return Row(
      children: [
        const SizedBox(width: 10),
        const _PulsingDot(),
        const SizedBox(width: 10),
        Text(FileUtils.formatDuration(state.recordingElapsedSeconds), style: theme.textTheme.bodyMedium),
        const Spacer(),
        AnimatedOpacity(
          opacity: state.isCancelling ? 0.25 : 1,
          duration: const Duration(milliseconds: 150),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chevron_left_rounded, size: 20, color: theme.colorScheme.onSurface.withValues(alpha: 0.55)),
              Text('Slide to cancel', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.55))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _trailingControl(ThemeData theme, ChatState state) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        final hasText = value.text.trim().isNotEmpty;
        if (hasText && !state.isRecording) {
          return IconButton(icon: const Icon(Icons.send_rounded), onPressed: () => _send(context), color: theme.colorScheme.primary);
        }
        final cubit = context.read<ChatCubit>();
        return GestureDetector(
          onTap: () {
            if (state.isRecording) {
              cubit.finishRecording(cancel: false);
            } else {
              cubit.startRecording();
            }
          },
          onLongPressStart: (_) => cubit.startRecording(),
          onLongPressMoveUpdate: (details) => cubit.updateRecordingCancelDrag(details.offsetFromOrigin.dx),
          onLongPressEnd: (_) => cubit.finishRecording(cancel: false),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(
              state.isRecording ? Icons.mic_rounded : Icons.mic_none_rounded,
              color: state.isCancelling ? AppColors.danger : theme.colorScheme.primary,
            ),
          ),
        );
      },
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
