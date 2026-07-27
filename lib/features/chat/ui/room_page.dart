import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/features/profile/models/profile_model.dart';
import 'package:chat_app/features/auth/ui/registration_page.dart';
import 'package:chat_app/features/chat/cubit/room_cubit.dart';
import 'package:chat_app/features/chat/ui/chat_page.dart';
import 'package:chat_app/features/profile/cubit/profile_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:timeago/timeago.dart';

/// Displays the list of chat threads
class RoomsPage extends StatelessWidget {
  const RoomsPage({super.key});

  static Route<void> route() {
    return MaterialPageRoute(
      builder: (context) => BlocProvider<RoomCubit>(
        create: (context) => RoomCubit(profilesCubit: context.read()<ProfilesCubit>())..initializeRooms(),
        child: const RoomsPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rooms'),
        actions: [
          TextButton(
            onPressed: () async {
              await supabase.auth.signOut();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(RegisterPage.route(), (route) => false);
              }
            },
            child: const Text('Logout'),
          ),
        ],
      ),
      body: BlocBuilder<RoomCubit, RoomState>(
        builder: (context, state) {
          if (state is RoomsLoading) {
            return preloader;
          } else if (state is RoomsLoaded) {
            final newUsers = state.newUsers;
            final rooms = state.rooms;
            return BlocBuilder<ProfilesCubit, ProfilesState>(
              builder: (context, state) {
                if (state is ProfilesLoaded) {
                  final profiles = state.profiles;
                  return Column(
                    children: [
                      _NewUsers(newUsers: newUsers),
                      Expanded(
                        child: ListView.builder(
                          itemCount: rooms.length,
                          itemBuilder: (context, index) {
                            final room = rooms[index];
                            final otherUser = profiles[room.otherUserId];

                            return ListTile(
                              onTap: () => Navigator.of(context).push(ChatPage.route(roomId: room.id)),
                              leading: CircleAvatar(child: otherUser == null ? preloader : Text(otherUser.username.substring(0, 2))),
                              title: Text(otherUser == null ? 'Loading...' : otherUser.username),
                              subtitle: room.lastMessage != null
                                  ? Text(room.lastMessage!.content ?? '', maxLines: 1, overflow: TextOverflow.ellipsis)
                                  : const Text('Room created'),
                              trailing: Text(format(room.lastMessage?.createdAt ?? room.createdAt, locale: 'en_short')),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                } else {
                  return preloader;
                }
              },
            );
            // }
            // } else if (state is RoomsEmpty) {
            //   final newUsers = state.newUsers;
            //   return Column(
            //     children: [
            //       _NewUsers(newUsers: newUsers),
            //       const Expanded(child: Center(child: Text('Start a chat by tapping on available users'))),
            //     ],
            //   );
          } else if (state is RoomsError) {
            return Center(child: Text(state.message));
          }
          throw UnimplementedError();
        },
      ),
    );
  }
}

class _NewUsers extends StatelessWidget {
  const _NewUsers({required this.newUsers});

  final List<Profile> newUsers;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: newUsers
            .map<Widget>(
              (user) => InkWell(
                onTap: () async {
                  try {
                    final roomId = await BlocProvider.of<RoomCubit>(context).createRoom(user.id);
                    if (!context.mounted) return;
                    Navigator.of(context).push(ChatPage.route(roomId: roomId));
                  } catch (_) {
                    context.showErrorSnackBar(message: 'Failed creating a new room');
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: SizedBox(
                    width: 60,
                    child: Column(
                      children: [
                        CircleAvatar(child: Text(user.username.substring(0, 2))),
                        const SizedBox(height: 8),
                        Text(user.username, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}
