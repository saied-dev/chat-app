import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/ui/widgets/message_meta_row.dart';
import 'package:flutter/material.dart';

import 'chat_bubble_container.dart';

class TextMessageBubble extends StatelessWidget {
  const TextMessageBubble({required this.message, required this.isRead, super.key, this.onRetry});

  final Message message;
  final bool isRead;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = message.isMine ? Colors.white : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary);

    return ChatBubbleContainer(
      isMine: message.isMine,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 3, top: 1),
            child: Text(message.content ?? '', style: TextStyle(color: textColor, fontSize: 15.5, height: 1.32)),
          ),
          MessageMetaRow(
            time: message.createdAt,
            isMine: message.isMine,
            sendStatus: message.sendStatus,
            isRead: isRead,
            onRetry: onRetry,
            light: message.isMine,
          ),
        ],
      ),
    );
  }
}
