import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/core/utils/formatters.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:flutter/material.dart';


import 'read_ticks.dart';

class MessageMetaRow extends StatelessWidget {
  const MessageMetaRow({
    required this.time, required this.isMine, super.key,
    this.sendStatus = MessageSendStatus.sent,
    this.isRead = false,
    this.onRetry,
    this.light = false,
  });

  final DateTime time;
  final bool isMine;
  final MessageSendStatus sendStatus;
  final bool isRead;
  final VoidCallback? onRetry;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final use24h = MediaQuery.of(context).alwaysUse24HourFormat;
    final secondaryColor = light ? Colors.white.withValues(alpha: 0.85) : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);

    if (sendStatus == MessageSendStatus.failed) {
      return GestureDetector(
        onTap: onRetry,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 13, color: AppColors.danger),
            SizedBox(width: 3),
            Text('tap to retry', style: TextStyle(fontSize: 11, color: AppColors.danger)),
          ],
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(formatClock(time, use24Hour: use24h), style: TextStyle(fontSize: 11, color: secondaryColor)),
        if (isMine) ...[
          const SizedBox(width: 3),
          if (sendStatus == MessageSendStatus.uploading)
            SizedBox(
              width: 10,
              height: 10,
              child: CircularProgressIndicator(strokeWidth: 1.5, color: secondaryColor),
            )
          else
            ReadTicks(isRead: isRead, color: light ? Colors.white : null),
        ],
      ],
    );
  }
}
