import 'dart:async';
import 'dart:developer' as dev;

import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/local_db/app_database.dart';
import 'package:chat_app/core/local_db/profile_mapper.dart';
import 'package:chat_app/features/profile/models/profile_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'profile_state.dart';

/// Local-first: [AppDatabase.watchProfiles] — not Supabase's realtime
/// stream directly — drives `state`. Once at least one profile (in
/// particular, the signed-in user's own) has synced down, this keeps
/// working fully offline: a dropped connection just means the cache
/// stops getting fresher, instead of the screen going blank.
class ProfilesCubit extends Cubit<ProfilesState> {
  ProfilesCubit({AppDatabase? db}) : _db = db ?? AppDatabase.instance, super(ProfilesInitial()) {
    _listen();
  }

  final AppDatabase _db;
  final Map<String, Profile> _profiles = {};
  StreamSubscription<List<LocalProfile>>? _localSub;
  StreamSubscription<List<Map<String, dynamic>>>? _remoteSub;
  Profile? myProfile;

  Profile? byId(String id) => _profiles[id];

  void _listen() {
    _localSub = _db.watchProfiles().listen((rows) {
      _profiles
        ..clear()
        ..addEntries(rows.map((row) => MapEntry(row.id, profileFromLocalRow(row))));

      final current = _profiles[myUserId];
      if (current != null) {
        myProfile = current;
        emit(ProfilesLoaded(profiles: Map.of(_profiles), myProfile: myProfile!));
      }
    });

    // Supabase realtime is now purely a sync source that keeps the local
    // cache current — the UI never reads from it directly, so a dropped
    // connection here just means the cache stops getting fresher.
    _remoteSub = supabase
        .from('profiles')
        .stream(primaryKey: ['id'])
        .listen(
          (rows) async {
            final profiles = rows.map((row) => Profile.fromMap(row));
            await _db.upsertProfiles(profiles.map((p) => p.toLocalCompanion()));
          },
          onError: (e, _) {
            dev.log(name: 'ProfileCubit._listen', 'loading profiles failed: $e');
          },
        );
  }

  Future<Profile?> getProfile(String userId) async {
    if (_profiles.containsKey(userId)) return _profiles[userId];

    final cached = await _db.getProfileOnce(userId);
    if (cached != null) {
      final profile = profileFromLocalRow(cached);
      _profiles[userId] = profile;
      return profile;
    }

    try {
      final data = await supabase.from('profiles').select().eq('id', userId).single();
      final profile = Profile.fromMap(data);
      await _db.upsertProfile(profile.toLocalCompanion());
      _profiles[userId] = profile;
      return profile;
    } catch (e) {
      dev.log(name: 'ProfileCubit.getProfile', 'getting profiles failed: $e');
      return null;
    }
  }

  Future<void> updateMyProfile({String? username, String? fullName, String? bio, String? avatarPath}) async {
    final updates = <String, dynamic>{};
    if (username != null) updates['username'] = username;
    if (fullName != null) updates['full_name'] = fullName;
    if (bio != null) updates['bio'] = bio;
    if (avatarPath != null) updates['avatar_path'] = avatarPath;
    if (updates.isEmpty) return;

    try {
      await supabase.from('profiles').update(updates).eq('id', myUserId);
      final updatedProfile = await supabase.from('profiles').select('*').eq('id', myUserId).single();
      final profile = Profile.fromMap(updatedProfile);
      // Writing to the local cache is what updates the UI — the watch
      // stream in _listen() picks it up immediately.
      await _db.upsertProfile(profile.toLocalCompanion());
    } catch (e) {
      dev.log(name: 'ProfileCubit.updateProfile', 'updating profile error is: $e');
    }
  }

  @override
  Future<void> close() {
    _localSub?.cancel();
    _remoteSub?.cancel();
    return super.close();
  }
}
