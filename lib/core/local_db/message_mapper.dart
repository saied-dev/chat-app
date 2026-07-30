import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:drift/drift.dart';

import 'app_database.dart';

/// Converts an app-level [Message] into the row shape Drift needs for a
/// write. Kept as a standalone extension (rather than living on
/// [Message] itself) so `message_model.dart` doesn't need to depend on
/// Drift at all.
extension MessageLocalRow on Message {
  LocalMessagesCompanion toLocalCompanion() {
    return LocalMessagesCompanion.insert(
      id: id,
      roomId: roomId,
      profileId: profileId,
      createdAt: createdAt,
      content: Value(content),
      messageType: Value(type.name),
      mediaPath: Value(mediaPath),
      mediaThumbnailPath: Value(mediaThumbnailPath),
      fileName: Value(fileName),
      fileSize: Value(fileSize),
      mimeType: Value(mimeType),
      durationSeconds: Value(durationSeconds),
      width: Value(width),
      height: Value(height),
      sendStatus: Value(sendStatus.name),
      localFilePath: Value(localFilePath),
      localThumbnailPath: Value(localThumbnailPath),
    );
  }
}

/// Converts a row read back from the local DB into the app-level
/// [Message] every UI widget already knows how to render.
Message messageFromLocalRow(LocalMessage row, {required String myUserId}) {
  return Message(
    id: row.id,
    roomId: row.roomId,
    profileId: row.profileId,
    content: row.content,
    createdAt: row.createdAt,
    isMine: row.profileId == myUserId,
    type: MessageType.fromString(row.messageType),
    mediaPath: row.mediaPath,
    mediaThumbnailPath: row.mediaThumbnailPath,
    fileName: row.fileName,
    fileSize: row.fileSize,
    mimeType: row.mimeType,
    durationSeconds: row.durationSeconds,
    width: row.width,
    height: row.height,
    sendStatus: MessageSendStatus.values.firstWhere((s) => s.name == row.sendStatus, orElse: () => MessageSendStatus.sent),
    localFilePath: row.localFilePath,
    localThumbnailPath: row.localThumbnailPath,
  );
}
