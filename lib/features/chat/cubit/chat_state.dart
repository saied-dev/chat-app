part of 'chat_cubit.dart';

enum ChatStatus { initial, empty, loaded, error }

@immutable
class ChatState {
  const ChatState({
    this.status = ChatStatus.initial,
    this.messages = const [],
    this.otherLastReadAt,
    this.uploadProgress = const {},
    this.errorMessage,
    this.isRecording = false,
    this.isCancelling = false,
    this.recordingElapsedSeconds = 0,
    this.recordingError,
  });

  final ChatStatus status;
  final List<Message> messages;

  final DateTime? otherLastReadAt;

  final Map<String, double> uploadProgress;

  final String? errorMessage;

  final bool isRecording;
  final bool isCancelling;
  final int recordingElapsedSeconds;

  final String? recordingError;

  ChatState copyWith({
    ChatStatus? status,
    List<Message>? messages,
    DateTime? otherLastReadAt,
    Map<String, double>? uploadProgress,
    String? errorMessage,
    bool? isRecording,
    bool? isCancelling,
    int? recordingElapsedSeconds,
    String? recordingError,
    bool clearRecordingError = false,
  }) {
    return ChatState(
      status: status ?? this.status,
      messages: messages ?? this.messages,
      otherLastReadAt: otherLastReadAt ?? this.otherLastReadAt,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      errorMessage: errorMessage ?? this.errorMessage,
      isRecording: isRecording ?? this.isRecording,
      isCancelling: isCancelling ?? this.isCancelling,
      recordingElapsedSeconds: recordingElapsedSeconds ?? this.recordingElapsedSeconds,
      recordingError: clearRecordingError ? null : (recordingError ?? this.recordingError),
    );
  }
}
