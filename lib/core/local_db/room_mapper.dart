import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/models/room.dart';
import 'package:drift/drift.dart';

import 'app_database.dart';

extension RoomLocalRow on Room {
  LocalRoomsCompanion toLocalCompanion() {
    final last = lastMessage;
    return LocalRoomsCompanion.insert(
      id: id,
      otherUserId: Value(otherUserId),
      createdAt: Value(createdAt),
      isPinned: Value(isPinned ?? false),
      isMuted: Value(isMuted ?? false),
      isArchived: Value(isArchived ?? false),
      myLastReadAt: Value(myLastReadAt),
      otherLastReadAt: Value(otherLastReadAt),
      unreadCount: Value(unreadCount),
      lastMessageId: Value(last?.id),
      lastMessageContent: Value(last?.content),
      lastMessageType: Value(last?.type.name),
      lastMessageProfileId: Value(last?.profileId),
      lastMessageCreatedAt: Value(last?.createdAt),
    );
  }
}

/// Reconstructs a [Room] from a cached row, including a minimal stand-in
/// [Message] for the last-message preview (built from the denormalized
/// `lastMessage*` columns — not a full message, just enough for the chat
/// list subtitle).
Room roomFromLocalRow(LocalRoom row, {required String myUserId}) {
  Message? lastMessage;
  if (row.lastMessageId != null && row.lastMessageCreatedAt != null) {
    lastMessage = Message(
      id: row.lastMessageId!,
      roomId: row.id,
      profileId: row.lastMessageProfileId ?? '',
      content: row.lastMessageContent,
      createdAt: row.lastMessageCreatedAt!,
      isMine: row.lastMessageProfileId == myUserId,
      type: MessageType.fromString(row.lastMessageType ?? 'text'),
    );
  }

  return Room(
    id: row.id,
    createdAt: row.createdAt ?? DateTime.now(),
    otherUserId: row.otherUserId ?? '',
    lastMessage: lastMessage,
    myLastReadAt: row.myLastReadAt,
    otherLastReadAt: row.otherLastReadAt,
    isPinned: row.isPinned,
    isMuted: row.isMuted,
    isArchived: row.isArchived,
    unreadCount: row.unreadCount,
  );
}
