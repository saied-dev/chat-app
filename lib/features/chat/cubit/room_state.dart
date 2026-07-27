part of 'room_cubit.dart';

@immutable
abstract class RoomState {}

class RoomsLoading extends RoomState {}

class RoomsLoaded extends RoomState {
  RoomsLoaded({required this.rooms, required this.archivedRooms, required this.newUsers});

  final List<Room> rooms;

  final List<Room> archivedRooms;

  final List<Profile> newUsers;
}

class RoomsError extends RoomState {
  RoomsError(this.message);

  final String message;
}
