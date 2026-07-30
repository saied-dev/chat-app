import 'dart:async';
import 'dart:developer' as dev;

import 'package:chat_app/core/constants/app_constants.dart';
import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/local_db/app_database.dart';
import 'package:chat_app/core/local_db/room_mapper.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/models/room.dart';
import 'package:chat_app/features/profile/cubit/profile_cubit.dart';
import 'package:chat_app/features/profile/models/profile_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'room_state.dart';

class RoomCubit extends Cubit<RoomState> {
  RoomCubit({required this.profilesCubit, AppDatabase? db}) : _db = db ?? AppDatabase.instance, super(RoomsLoading());
  final ProfilesCubit profilesCubit;
  final AppDatabase _db;
  late final String _myUserId;
  List<Profile> _newUsers = [];
  List<Room> _rooms = [];

  final Map<String, StreamSubscription<List<Map<String, dynamic>>>> _messagePreviewSubs = {};
  StreamSubscription<List<Map<String, dynamic>>>? _participantsSub;
  bool _initialized = false;

  Future<void> initializeRooms() async {
    if (_initialized) return;
    _initialized = true;
    _myUserId = myUserId;

    // Local-first: paint whatever was cached from the last successful
    // sync immediately, before the network is even touched. This is
    // what keeps the chat list from going blank when offline.
    final cachedRooms = await _db.getRoomsOnce();
    if (cachedRooms.isNotEmpty) {
      _rooms = cachedRooms.map((r) => roomFromLocalRow(r, myUserId: _myUserId)).toList();
      _sortAndEmit(persist: false);
    }

    try {
      final data = await supabase.from('profiles').select().not('id', 'eq', _myUserId).order('created_at').limit(20);
      _newUsers = (data as List).map((m) => Profile.fromMap(m as Map<String, dynamic>)).toList();
      if (state is RoomsLoaded) _sortAndEmit(persist: false);
    } catch (e) {
      dev.log(name: 'RoomCubit.initializeRooms', 'loading profiles failed: $e');

      _newUsers = [];
    }

    _participantsSub = supabase
        .from('room_participants')
        .stream(primaryKey: ['room_id', 'profile_id'])
        .listen(
          (rows) => _rebuildRooms(rows),
          onError: (e, _) {
            dev.log(name: 'RoomCubit.initializeRooms', 'room participants stream failed: $e');
            // Only surface a hard error if there's truly nothing to show
            // (e.g. first-ever launch with no connectivity yet) —
            // otherwise keep showing whatever's cached/already loaded
            // rather than blanking the screen on a dropped connection.
            if (_rooms.isEmpty) emit(RoomsError('Error loading rooms: $e'));
          },
        );
  }

  void _rebuildRooms(List<Map<String, dynamic>> rows) {
    final byRoom = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      byRoom.putIfAbsent(row['room_id'] as String, () => []).add(row);
    }

    final newRooms = <Room>[];
    for (final entry in byRoom.entries) {
      Map<String, dynamic>? mine;
      Map<String, dynamic>? other;
      for (final row in entry.value) {
        if (row['profile_id'] == _myUserId) {
          mine = row;
        } else {
          other = row;
        }
      }
      // Skip rooms where either side's participant row hasn't landed yet.
      if (mine == null || other == null) continue;

      Message? existingLastMessage;
      var existingUnread = 0;
      for (final room in _rooms) {
        if (room.id == entry.key) {
          existingLastMessage = room.lastMessage;
          existingUnread = room.unreadCount;
          break;
        }
      }

      newRooms.add(
        Room(
          id: entry.key,
          createdAt: DateTime.parse(mine['created_at'] as String).toLocal(),
          otherUserId: other['profile_id'] as String,
          lastMessage: existingLastMessage,
          unreadCount: existingUnread,
          myLastReadAt: mine['last_read_at'] != null ? DateTime.parse(mine['last_read_at'] as String).toLocal() : null,
          otherLastReadAt: other['last_read_at'] != null ? DateTime.parse(other['last_read_at'] as String).toLocal() : null,
          isPinned: (mine['is_pinned'] as bool?) ?? false,
          isMuted: (mine['is_muted'] as bool?) ?? false,
          isArchived: (mine['is_archived'] as bool?) ?? false,
        ),
      );

      _messagePreviewSubs.putIfAbsent(entry.key, () => _subscribeToRoomMessages(entry.key));

      profilesCubit.getProfile((other['profile_id']) as String);
    }

    final currentIds = byRoom.keys.toSet();
    _messagePreviewSubs.removeWhere((roomId, sub) {
      if (!currentIds.contains(roomId)) {
        sub.cancel();
        return true;
      }
      return false;
    });

    _rooms = newRooms;
    _sortAndEmit();
  }

  StreamSubscription<List<Map<String, dynamic>>> _subscribeToRoomMessages(String roomId) {
    return supabase
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('room_id', roomId)
        .order('created_at')
        .limit(AppConfig.roomPreviewStreamLimit)
        .listen((rows) {
          final index = _rooms.indexWhere((r) => r.id == roomId);
          if (index == -1) return;

          final messages = rows.map((row) => Message.fromMap(map: row, myUserId: _myUserId)).toList();
          final last = messages.isEmpty ? null : messages.first;
          final myReadAt = _rooms[index].myLastReadAt;
          final unread = messages.where((m) {
            if (m.profileId == _myUserId) return false;
            if (myReadAt == null) return true;
            return m.createdAt.isAfter(myReadAt);
          }).length;

          _rooms[index] = _rooms[index].copyWith(lastMessage: last, clearLastMessage: last == null, unreadCount: unread);
          _sortAndEmit();
        });
  }

  void _sortAndEmit({bool persist = true}) {
    final sorted = [..._rooms]
      ..sort((a, b) {
        if (a.isPinned != b.isPinned) return (a.isPinned??false) ? -1 : 1;
        final at = a.lastMessage?.createdAt ?? a.createdAt;
        final bt = b.lastMessage?.createdAt ?? b.createdAt;
        return bt.compareTo(at);
      });
    emit(
      RoomsLoaded(rooms: sorted.where((r) => !(r.isArchived??false)).toList(), archivedRooms: sorted.where((r) => (r.isArchived??false)).toList(), newUsers: _newUsers),
    );

    if (persist) {
      // Fire-and-forget: keeps the local cache fresh so the next offline
      // launch has something to paint immediately. Never blocks the UI.
      unawaited(_db.upsertRoomSnapshots(sorted.map((r) => r.toLocalCompanion())));
    }
  }

  /// Creates or returns the existing 1:1 room id for the given user.
  Future<String> createRoom(String otherUserId) async {
    final data = await supabase.rpc('create_new_room', params: {'other_user_id': otherUserId});
    return data as String;
  }

  Future<void> setPinned(String roomId, bool pinned) => _updateAndPersist(roomId, isPinned: pinned, column: 'is_pinned', value: pinned);

  Future<void> setMuted(String roomId, bool muted) => _updateAndPersist(roomId, isMuted: muted, column: 'is_muted', value: muted);

  Future<void> setArchived(String roomId, bool archived) => _updateAndPersist(roomId, isArchived: archived, column: 'is_archived', value: archived);

  Future<void> _updateAndPersist(
    String roomId, {
    required String column,
    required bool value,
    bool? isPinned,
    bool? isMuted,
    bool? isArchived,
  }) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index != -1) {
      _rooms[index] = _rooms[index].copyWith(isPinned: isPinned, isMuted: isMuted, isArchived: isArchived);
      _sortAndEmit();
    }
    try {
      await supabase.from('room_participants').update({column: value}).eq('room_id', roomId).eq('profile_id', _myUserId);
    } catch (_) {
      // The next realtime snapshot will reconcile if this failed silently.
    }
  }

  /// Rewinds my `last_read_at` for this room to just before the last
  /// message, so it shows up unread again in the list.
  Future<void> markAsUnread(String roomId) async {
    final index = _rooms.indexWhere((r) => r.id == roomId);
    if (index == -1) return;
    final last = _rooms[index].lastMessage;
    final newReadAt = (last?.createdAt ?? DateTime.now()).subtract(const Duration(seconds: 1));
    try {
      await supabase
          .from('room_participants')
          .update({'last_read_at': newReadAt.toUtc().toIso8601String()})
          .eq('room_id', roomId)
          .eq('profile_id', _myUserId);
    } catch (_) {}
  }

  /// Removes the conversation from *my* chat list only — the other
  /// participant keeps their copy and the message history is untouched.
  Future<void> deleteRoomForMe(String roomId) async {
    _rooms.removeWhere((r) => r.id == roomId);
    _messagePreviewSubs.remove(roomId)?.cancel();
    _sortAndEmit();
    unawaited(_db.deleteRoom(roomId));
    try {
      await supabase.from('room_participants').delete().eq('room_id', roomId).eq('profile_id', _myUserId);
    } catch (_) {}
  }

  @override
  Future<void> close() {
    _participantsSub?.cancel();
    for (final sub in _messagePreviewSubs.values) {
      sub.cancel();
    }
    return super.close();
  }
}
