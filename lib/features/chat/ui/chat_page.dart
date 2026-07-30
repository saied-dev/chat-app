import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/utils/formatters.dart';
import 'package:chat_app/core/widgets/user_avatar.dart';
import 'package:chat_app/features/chat/cubit/chat_cubit.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/ui/widgets/chat_input_bar.dart';
import 'package:chat_app/features/chat/ui/widgets/chat_wallpaper.dart';
import 'package:chat_app/features/chat/ui/widgets/day_divider.dart';
import 'package:chat_app/features/chat/ui/widgets/message_bubble.dart';
import 'package:chat_app/features/profile/cubit/profile_cubit.dart';
import 'package:chat_app/features/profile/ui/contact_info_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({required this.roomId, super.key});

  final String roomId;

  static Route<void> route({required String roomId}) {
    return MaterialPageRoute(builder: (_) => ChatPage(roomId: roomId));
  }

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  String? _otherUserId;

  @override
  void initState() {
    super.initState();
    _resolveOtherUser();
  }

  Future<void> _resolveOtherUser() async {
    try {
      final row = await supabase
          .from('room_participants')
          .select('profile_id')
          .eq('room_id', widget.roomId)
          .neq('profile_id', myUserId)
          .limit(1)
          .single();
      final otherId = row['profile_id'] as String;
      if (mounted) {
        context.read<ProfilesCubit>().getProfile(otherId);
        setState(() => _otherUserId = otherId);
      }
    } catch (_) {
      if (mounted) setState(() => _otherUserId = '');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_otherUserId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return BlocProvider(
      create: (_) => ChatCubit(roomId: widget.roomId),
      child: _ChatView(otherUserId: _otherUserId!, roomId: widget.roomId),
    );
  }
}

class _ChatView extends StatelessWidget {
  const _ChatView({required this.otherUserId, required this.roomId});

  final String otherUserId;
  final String roomId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profilesCubit = context.watch<ProfilesCubit>();
    final otherProfile = profilesCubit.byId(otherUserId);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: GestureDetector(
          onTap: otherProfile == null ? null : () => Navigator.of(context).push(ContactInfoPage.route(profile: otherProfile, roomId: roomId)),
          child: Row(
            children: [
              UserAvatar(
                avatarPath: otherProfile?.avatarPath,
                initials: otherProfile?.initials ?? '?',
                radius: 18,
                showOnlineDot: true,
                isOnline: otherProfile?.isOnline ?? false,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      otherProfile?.displayName ?? 'Loading…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(fontSize: 16.5),
                    ),
                    Text(
                      otherProfile == null ? '' : (otherProfile.isOnline ? 'online' : formatLastSeen(otherProfile.lastSeenAt)),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ChatWallpaper(
              child: BlocBuilder<ChatCubit, ChatState>(
                // Voice-recording fields tick every ~200ms while recording;
                // without this guard the whole message list would rebuild
                // on every tick even though none of the messages changed.
                buildWhen: (previous, current) =>
                    previous.status != current.status ||
                    previous.messages != current.messages ||
                    previous.otherLastReadAt != current.otherLastReadAt ||
                    previous.uploadProgress != current.uploadProgress,
                builder: (context, state) {
                  if (state.status == ChatStatus.error) {
                    return Center(child: Text(state.errorMessage ?? 'Something went wrong'));
                  }
                  if (state.status == ChatStatus.empty) {
                    return Center(
                      child: Text(
                        'No messages yet. Say hi',
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.5)),
                      ),
                    );
                  }
                  if (state.status != ChatStatus.loaded) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final timeline = _buildTimeline(state.messages);
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    itemCount: timeline.length,
                    itemBuilder: (context, index) {
                      final item = timeline[index];
                      if (item is _DividerItem) {
                        return DayDivider(date: item.date);
                      }
                      final entry = item as _MessageItem;
                      final message = entry.message;
                      final isRead = message.isMine && state.otherLastReadAt != null && !state.otherLastReadAt!.isBefore(message.createdAt);
                      return MessageBubble(
                        key: ValueKey('messageKey${message.id}'),
                        message: message,
                        isRead: isRead,
                        showAvatar: entry.showAvatar,
                        otherInitials: otherProfile?.initials ?? '?',
                        otherAvatarPath: otherProfile?.avatarPath,
                        uploadProgress: state.uploadProgress[message.id],
                        onRetry: () => context.read<ChatCubit>().retrySend(message.id),
                        onDelete: () => context.read<ChatCubit>().deleteMessage(message),
                        cancel: () => context.read<ChatCubit>().discardFailedMessage(message.id),
                      );
                    },
                  );
                },
              ),
            ),
          ),
          const ChatInputBar(),
        ],
      ),
    );
  }
}

sealed class _TimelineItem {}

class _MessageItem extends _TimelineItem {
  _MessageItem(this.message, this.showAvatar);

  final Message message;
  final bool showAvatar;
}

class _DividerItem extends _TimelineItem {
  _DividerItem(this.date);

  final DateTime date;
}

List<_TimelineItem> _buildTimeline(List<Message> messages) {
  final items = <_TimelineItem>[];
  for (var i = 0; i < messages.length; i++) {
    final message = messages[i];
    final showAvatar = i == 0 || messages[i - 1].profileId != message.profileId;
    items.add(_MessageItem(message, showAvatar));

    final isOldestOfDay = i == messages.length - 1 || !isSameDay(message.createdAt, messages[i + 1].createdAt);
    if (isOldestOfDay) {
      items.add(_DividerItem(message.createdAt));
    }
  }
  return items;
}
