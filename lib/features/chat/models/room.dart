import 'package:chat_app/features/chat/models/message_model.dart';

class Room {
  Room({
    required this.id,
    required this.createdAt,
    required this.otherUserId,
    this.lastMessage,
    this.myLastReadAt,
    this.otherLastReadAt,
    this.isPinned = false,
    this.isMuted = false,
    this.isArchived = false,
    this.unreadCount = 0,
  });

  /// ID of the room.
  final String id;

  /// Date and time when the room was created.
  final DateTime createdAt;

  /// ID of the user on the other side of this 1:1 conversation.
  final String otherUserId;

  /// Most recent message in the room (loaded from the live preview
  /// stream), or `null` if nothing has been sent yet.
  final Message? lastMessage;

  /// When the signed-in user last opened/read this room.
  final DateTime? myLastReadAt;

  /// When the other participant last opened/read this room — compared
  /// against a message's `createdAt` to render single vs. double ticks.
  final DateTime? otherLastReadAt;

  final bool? isPinned;
  final bool?isMuted;
  final bool? isArchived;

  /// Number of messages from the other participant created after
  /// [myLastReadAt].
  final int unreadCount;

  /// Whether a message I sent has been read by the other participant.
  bool isReadByOther(DateTime messageCreatedAt) {
    if (otherLastReadAt == null) return false;
    return !otherLastReadAt!.isBefore(messageCreatedAt);
  }

  Room copyWith({
    DateTime? createdAt,
    String? otherUserId,
    Message? lastMessage,
    bool clearLastMessage = false,
    DateTime? myLastReadAt,
    DateTime? otherLastReadAt,
    bool? isPinned,
    bool? isMuted,
    bool? isArchived,
    int? unreadCount,
  }) {
    return Room(
      id: id,
      createdAt: createdAt ?? this.createdAt,
      otherUserId: otherUserId ?? this.otherUserId,
      lastMessage: clearLastMessage ? null : (lastMessage ?? this.lastMessage),
      myLastReadAt: myLastReadAt ?? this.myLastReadAt,
      otherLastReadAt: otherLastReadAt ?? this.otherLastReadAt,
      isPinned: isPinned ?? this.isPinned,
      isMuted: isMuted ?? this.isMuted,
      isArchived: isArchived ?? this.isArchived,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}
