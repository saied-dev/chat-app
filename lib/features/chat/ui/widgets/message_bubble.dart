import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/core/widgets/user_avatar.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bubbles/file_message_bubble.dart';
import 'bubbles/image_message_bubble.dart';
import 'bubbles/text_message_bubble.dart';
import 'bubbles/video_message_bubble.dart';
import 'bubbles/voice_message_bubble.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    required this.message,
    required this.isRead,
    required this.showAvatar,
    required this.otherInitials,
    required this.onRetry,
    required this.onDelete,
    super.key,
    this.otherAvatarPath,
    this.uploadProgress,
    this.cancel,
  });

  final Message message;
  final bool isRead;
  final bool showAvatar;
  final String otherInitials;
  final String? otherAvatarPath;
  final double? uploadProgress;
  final VoidCallback onRetry;
  final VoidCallback onDelete;
  final VoidCallback? cancel;

  Widget _content() {
    switch (message.type) {
      case MessageType.text:
        return TextMessageBubble(message: message, isRead: isRead, onRetry: onRetry);
      case MessageType.image:
        return ImageMessageBubble(message: message, isRead: isRead, onRetry: onRetry, uploadProgress: uploadProgress, onCancel: cancel);
      case MessageType.video:
        return VideoMessageBubble(message: message, isRead: isRead, onRetry: onRetry, uploadProgress: uploadProgress, onCancel: cancel);
      case MessageType.voice:
        return VoiceMessageBubble(message: message, isRead: isRead, onRetry: onRetry, uploadProgress: uploadProgress, onCancel: cancel);
      case MessageType.audio:
      case MessageType.file:
        return FileMessageBubble(message: message, isRead: isRead, onRetry: onRetry, uploadProgress: uploadProgress, onCancel: cancel);
    }
  }

  void _showMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              if (message.type == MessageType.text)
                ListTile(
                  leading: const Icon(Icons.copy_rounded),
                  title: const Text('Copy'),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: message.content ?? ''));
                    Navigator.of(sheetContext).pop();
                  },
                ),
              if (message.isMine)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                  title: const Text('Delete', style: TextStyle(color: AppColors.danger)),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onDelete();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 2, left: message.isMine ? 48 : 8, right: message.isMine ? 8 : 48),
      child: Row(
        mainAxisAlignment: message.isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!message.isMine) ...[
            SizedBox(
              width: 28,
              child: showAvatar ? UserAvatar(avatarPath: otherAvatarPath, initials: otherInitials, radius: 14) : const SizedBox.shrink(),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: GestureDetector(onLongPress: () => _showMenu(context), child: _content()),
          ),
        ],
      ),
    );
  }
}
