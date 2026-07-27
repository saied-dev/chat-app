part of 'chat_cubit.dart';

@immutable
abstract class ChatState {}

class ChatInitial extends ChatState {}

class ChatLoaded extends ChatState {
  ChatLoaded({required this.messages, this.otherLastReadAt, this.uploadProgress = const {}});

  final List<Message> messages;

  /// When the other participant last read this room — used to render
  /// single vs. double read ticks on messages I sent.
  final DateTime? otherLastReadAt;


  final Map<String, double> uploadProgress;
}

class ChatEmpty extends ChatState {
  ChatEmpty({this.otherLastReadAt});
  final DateTime? otherLastReadAt;
}

class ChatError extends ChatState {
  ChatError(this.message);
  final String message;
}
