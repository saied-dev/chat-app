part of 'profile_cubit.dart';

@immutable
abstract class ProfilesState {}

class ProfilesInitial extends ProfilesState {}

class ProfilesLoaded extends ProfilesState {
  ProfilesLoaded({required this.profiles, required this.myProfile});

  final Profile myProfile;

  final Map<String, Profile> profiles;
}
