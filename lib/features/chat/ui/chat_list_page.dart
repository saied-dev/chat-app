import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/core/widgets/user_avatar.dart';
import 'package:chat_app/features/chat/cubit/room_cubit.dart';
import 'package:chat_app/features/chat/models/room.dart';
import 'package:chat_app/features/chat/ui/chat_page.dart';
import 'package:chat_app/features/chat/ui/new_chat_page.dart';
import 'package:chat_app/features/chat/ui/widgets/chat_list_tile.dart';
import 'package:chat_app/features/profile/cubit/profile_cubit.dart';
import 'package:chat_app/features/profile/models/profile_model.dart';
import 'package:chat_app/features/profile/ui/settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_slidable/flutter_slidable.dart';

class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key});

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();

    _searchController.addListener(() => setState(() => _query = _searchController.text.trim().toLowerCase()));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openNewChat() async {
    final createdRoomId = await Navigator.of(context).push<String?>(NewChatPage.route());
    if (createdRoomId != null && mounted) {
      Navigator.of(context).push(ChatPage.route(roomId: createdRoomId));
    }
  }

  void _openChat(Room room) {
    Navigator.of(context).push(ChatPage.route(roomId: room.id));
  }

  void _showRoomMenu(Room room) {
    final roomCubit = context.read<RoomCubit>();
    final pined = room.isPinned ?? false;
    final muted = room.isMuted ?? false;
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.mark_chat_unread_outlined),
                title: const Text('Mark as Unread'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  roomCubit.markAsUnread(room.id);
                },
              ),
              ListTile(
                leading: Icon(pined ? Icons.push_pin_rounded : Icons.push_pin_outlined),
                title: Text(pined ? 'Unpin' : 'Pin'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  roomCubit.setPinned(room.id, !pined);
                },
              ),
              ListTile(
                leading: Icon(muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined),
                title: Text(muted ? 'Unmute' : 'Mute'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  roomCubit.setMuted(room.id, !muted);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                title: const Text('Delete', style: TextStyle(color: AppColors.danger)),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmDelete(room);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(Room room) async {
    final roomCubit = context.read<RoomCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete chat?'),
          content: const Text('This removes the conversation from your chat list.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete', style: TextStyle(color: AppColors.danger)),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      roomCubit.deleteRoomForMe(room.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final myProfile = context.watch<ProfilesCubit>().myProfile;

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: GestureDetector(
            onTap: () => Navigator.of(context).push(SettingsPage.route()),
            child: UserAvatar(avatarPath: myProfile?.avatarPath, initials: myProfile?.initials ?? '', radius: 17),
          ),
        ),
        title: const Text('Chats'),
        actions: [IconButton(icon: const Icon(Icons.mode_edit_rounded), tooltip: 'New chat', onPressed: _openNewChat)],
      ),
      body: BlocProvider<RoomCubit>(
        create: (context) => RoomCubit(profilesCubit: context.read<ProfilesCubit>())..initializeRooms(),
        child: BlocBuilder<RoomCubit, RoomState>(
          builder: (context, state) {
            if (state is RoomsError) {
              return Center(child: Text(state.message));
            }
            if (state is! RoomsLoaded) {
              return const Center(child: CircularProgressIndicator());
            }

            final profilesCubit = context.watch<ProfilesCubit>();
            final filteredRooms = _query.isEmpty
                ? state.rooms
                : state.rooms.where((room) {
                    final profile = profilesCubit.byId(room.otherUserId);
                    final name = (profile?.displayName ?? '').toLowerCase();
                    final username = (profile?.username ?? '').toLowerCase();
                    return name.contains(_query) || username.contains(_query);
                  }).toList();

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: 'Search for messages or users',
                      prefixIcon: Icon(Icons.search_rounded, size: 20),
                      isDense: true,
                    ),
                  ),
                ),
                if (_query.isEmpty && state.newUsers.isNotEmpty)
                  _NewChatsStrip(
                    profiles: state.newUsers,
                    onTap: (profile) async {
                      final roomId = await context.read<RoomCubit>().createRoom(profile.id);
                      if (context.mounted) Navigator.of(context).push(ChatPage.route(roomId: roomId));
                    },
                  ),
                if (_query.isEmpty && state.archivedRooms.isNotEmpty)
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.blueGrey,
                      child: Icon(Icons.archive_rounded, color: Colors.white, size: 18),
                    ),
                    title: const Text('Archived Chats'),
                    trailing: Text('${state.archivedRooms.length}'),
                    onTap: () => Navigator.of(context).push(_ArchivedChatsPage.route()),
                  ),
                Expanded(
                  child: filteredRooms.isEmpty
                      ? _EmptyState(hasQuery: _query.isNotEmpty)
                      : ListView.separated(
                          itemCount: filteredRooms.length,
                          separatorBuilder: (_, _) => const Divider(height: 1, indent: 78),
                          itemBuilder: (context, index) {
                            final room = filteredRooms[index];
                            final pined = room.isPinned ?? false;
                            final muted = room.isMuted ?? false;
                            final profile = profilesCubit.byId(room.otherUserId);
                            return Slidable(
                              key: ValueKey(room.id),
                              startActionPane: ActionPane(
                                motion: const DrawerMotion(),
                                extentRatio: 0.24,
                                children: [
                                  SlidableAction(
                                    onPressed: (_) => context.read<RoomCubit>().setPinned(room.id, !pined),
                                    backgroundColor: Theme.of(context).colorScheme.primary,
                                    foregroundColor: Colors.white,
                                    icon: pined ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                                    label: pined ? 'Unpin' : 'Pin',
                                  ),
                                ],
                              ),
                              endActionPane: ActionPane(
                                motion: const DrawerMotion(),
                                extentRatio: 0.66,
                                children: [
                                  SlidableAction(
                                    onPressed: (_) => context.read<RoomCubit>().setMuted(room.id, !muted),
                                    backgroundColor: AppColors.warning,
                                    foregroundColor: Colors.white,
                                    icon: muted ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
                                    label: muted ? 'Unmute' : 'Mute',
                                  ),
                                  SlidableAction(
                                    onPressed: (_) => context.read<RoomCubit>().setArchived(room.id, true),
                                    backgroundColor: Colors.blueGrey,
                                    foregroundColor: Colors.white,
                                    icon: Icons.archive_rounded,
                                    label: 'Archive',
                                  ),
                                  SlidableAction(
                                    onPressed: (_) => _confirmDelete(room),
                                    backgroundColor: AppColors.danger,
                                    foregroundColor: Colors.white,
                                    icon: Icons.delete_rounded,
                                    label: 'Delete',
                                  ),
                                ],
                              ),
                              child: GestureDetector(
                                onLongPress: () => _showRoomMenu(room),
                                child: ChatListTile(room: room, otherProfile: profile, onTap: () => _openChat(room)),
                              ),
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NewChatsStrip extends StatelessWidget {
  const _NewChatsStrip({required this.profiles, required this.onTap});

  final List<Profile> profiles;
  final void Function(Profile) onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 92,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        itemCount: profiles.length,
        itemBuilder: (context, index) {
          final profile = profiles[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: GestureDetector(
              onTap: () => onTap(profile),
              child: SizedBox(
                width: 68,
                child: Column(
                  children: [
                    UserAvatar(avatarPath: profile.avatarPath, initials: profile.initials, radius: 28),
                    const SizedBox(height: 5),
                    Text(profile.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.hasQuery});

  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasQuery ? Icons.search_off_rounded : Icons.chat_bubble_outline_rounded,
              size: 56,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 16),
            Text(hasQuery ? 'No results' : 'No chats yet', style: theme.textTheme.titleMedium),
            if (!hasQuery) ...[
              const SizedBox(height: 6),
              Text(
                'Tap the compose icon to start a conversation',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.55)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ArchivedChatsPage extends StatelessWidget {
  const _ArchivedChatsPage();

  static Route<void> route() => MaterialPageRoute(builder: (_) => const _ArchivedChatsPage());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Archived Chats')),
      body: BlocBuilder<RoomCubit, RoomState>(
        builder: (context, state) {
          if (state is! RoomsLoaded) return const SizedBox.shrink();
          final profilesCubit = context.watch<ProfilesCubit>();
          if (state.archivedRooms.isEmpty) {
            return const Center(child: Text('No archived chats'));
          }
          return ListView.separated(
            itemCount: state.archivedRooms.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 78),
            itemBuilder: (context, index) {
              final room = state.archivedRooms[index];
              final profile = profilesCubit.byId(room.otherUserId);
              return Slidable(
                key: ValueKey(room.id),
                endActionPane: ActionPane(
                  motion: const DrawerMotion(),
                  extentRatio: 0.3,
                  children: [
                    SlidableAction(
                      onPressed: (_) => context.read<RoomCubit>().setArchived(room.id, false),
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      icon: Icons.unarchive_rounded,
                      label: 'Unarchive',
                    ),
                  ],
                ),
                child: ChatListTile(
                  room: room,
                  otherProfile: profile,
                  onTap: () => Navigator.of(context).push(ChatPage.route(roomId: room.id)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
