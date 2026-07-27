import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/core/utils/formatters.dart';
import 'package:chat_app/core/widgets/user_avatar.dart';
import 'package:chat_app/features/auth/models/profile_model.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/models/room.dart';
import 'package:flutter/material.dart';
import 'read_ticks.dart';

class ChatListTile extends StatelessWidget {
  const ChatListTile({required this.room, required this.otherProfile, required this.onTap, super.key});

  final Room room;
  final Profile? otherProfile;
  final VoidCallback onTap;

  String _previewText() {
    final last = room.lastMessage;
    if (last == null) return 'Say hello';
    final prefix = last.isMine ? 'You: ' : '';
    switch (last.type) {
      case MessageType.text:
        return '$prefix${last.content ?? ''}';
      case MessageType.image:
        final caption = last.content;
        return '$prefix📷 Photo${caption != null && caption.isNotEmpty ? ' — $caption' : ''}';
      case MessageType.video:
        return '$prefix🎥 Video';
      case MessageType.voice:
        return '$prefix🎤 Voice message';
      case MessageType.audio:
        return '$prefix🎵 ${last.fileName ?? 'Audio'}';
      case MessageType.file:
        return '$prefix📄 ${last.fileName ?? 'File'}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final name = otherProfile?.displayName ?? 'Unknown user';
    final unread = room.unreadCount;
    final use24h = MediaQuery.of(context).alwaysUse24HourFormat;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            UserAvatar(
              avatarPath: otherProfile?.avatarPath,
              initials: otherProfile?.initials ?? '?',
              radius: 27,
              showOnlineDot: true,
              isOnline: otherProfile?.isOnline ?? false,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(fontSize: 16),
                        ),
                      ),
                      if (room.isMuted)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(Icons.notifications_off_rounded, size: 15, color: secondary),
                        ),
                      if (room.lastMessage != null)
                        Text(
                          formatChatListTimestamp(room.lastMessage!.createdAt, use24Hour: use24h),
                          style: TextStyle(fontSize: 12.5, color: unread > 0 ? theme.colorScheme.primary : secondary),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (room.lastMessage?.isMine ?? false)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: ReadTicks(isRead: room.isReadByOther(room.lastMessage!.createdAt)),
                        ),
                      Expanded(
                        child: Text(
                          _previewText(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14.5, color: secondary),
                        ),
                      ),
                      if (unread > 0)
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          constraints: const BoxConstraints(minWidth: 20),
                          decoration: BoxDecoration(
                            color: room.isMuted ? secondary : AppColors.unreadBadge,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$unread',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        )
                      else if (room.isPinned)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Icon(Icons.push_pin_rounded, size: 14, color: secondary),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
