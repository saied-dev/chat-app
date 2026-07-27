import 'dart:async';
import 'dart:developer' as dev;

import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/features/profile/models/profile_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'profile_state.dart';

class ProfilesCubit extends Cubit<ProfilesState> {
  ProfilesCubit() : super(ProfilesInitial()) {
    _listen();
  }

  final Map<String, Profile> _profiles = {};
  StreamSubscription<List<Map<String, dynamic>>>? _subscription;

  Profile? get me {
    final id = supabase.auth.currentUser?.id;
    if (id == null) return null;
    return _profiles[id];
  }

  Profile? byId(String id) => _profiles[id];

  void _listen() {
    _subscription = supabase
        .from('profiles')
        .stream(primaryKey: ['id'])
        .listen(
          (rows) {
            for (final row in rows) {
              final profile = Profile.fromMap(row);
              _profiles[profile.id] = profile;
            }
            emit(ProfilesLoaded(profiles: Map.of(_profiles)));
          },
          onError: (e, _) {
            dev.log(name: 'ProfileCubit._listen', 'loading profiles failed: $e');
          },
        );
  }

  Future<Profile?> getProfile(String userId) async {
    if (_profiles.containsKey(userId)) return _profiles[userId];
    try {
      final data = await supabase.from('profiles').select().eq('id', userId).single();
      final profile = Profile.fromMap(data);
      _profiles[userId] = profile;
      emit(ProfilesLoaded(profiles: Map.of(_profiles)));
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
    await supabase.from('profiles').update(updates).eq('id', myUserId);
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
