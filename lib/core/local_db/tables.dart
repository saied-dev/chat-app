import 'package:drift/drift.dart';

/// Local cache of a chat room, kept in sync by [RoomCubit]. This is what
/// [RoomCubit.initializeRooms] reads first — before touching the network
/// at all — so the chat list has something to show immediately even
/// offline. `otherUserId`/`createdAt` alone are also written eagerly by
/// [ChatCubit] as a stub so [LocalMessages.roomId] always has a valid
/// foreign key to point at, even before a full [RoomCubit] sync has run.
class LocalRooms extends Table {
  TextColumn get id => text()();

  TextColumn get otherUserId => text().nullable()();

  DateTimeColumn get createdAt => dateTime().nullable()();

  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();

  BoolColumn get isMuted => boolean().withDefault(const Constant(false))();

  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  DateTimeColumn get myLastReadAt => dateTime().nullable()();

  DateTimeColumn get otherLastReadAt => dateTime().nullable()();

  IntColumn get unreadCount => integer().withDefault(const Constant(0))();

  // Denormalized last-message preview, so rendering the chat list
  // doesn't need a join against LocalMessages just for a subtitle.
  TextColumn get lastMessageId => text().nullable()();

  TextColumn get lastMessageContent => text().nullable()();

  TextColumn get lastMessageType => text().nullable()();

  TextColumn get lastMessageProfileId => text().nullable()();

  DateTimeColumn get lastMessageCreatedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Local cache of a profile, kept in sync by [ProfilesCubit]. Used
/// everywhere a name/avatar is shown (chat list, message bubbles,
/// contact info) so those keep working offline once at least one
/// successful sync has happened.
class LocalProfiles extends Table {
  TextColumn get id => text()();

  TextColumn get username => text()();

  TextColumn get fullName => text().nullable()();

  TextColumn get avatarPath => text().nullable()();

  TextColumn get bio => text().nullable()();

  TextColumn get status => text().withDefault(const Constant('offline'))();

  DateTimeColumn get lastSeenAt => dateTime().nullable()();

  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Local-first message cache. This table — not any in-memory map — is
/// the single source of truth [ChatCubit] reads from: writes land here
/// first (whether typed locally or synced down from Supabase), and the
/// UI is driven entirely by [AppDatabase.watchMessages], a reactive
/// query that re-emits automatically on every insert/update/delete.
///
/// `profileId` deliberately isn't a foreign key into [LocalProfiles]:
/// messages and profiles sync independently (different cubits, no
/// ordering guarantee between them), so enforcing that relation could
/// reject a message that arrives before its sender's profile has synced
/// down for the first time.
@TableIndex(name: 'idx_local_messages_room_created', columns: {#roomId, #createdAt})
class LocalMessages extends Table {
  TextColumn get id => text()();

  TextColumn get roomId => text().references(LocalRooms, #id)();

  TextColumn get profileId => text()();

  TextColumn get content => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();

  TextColumn get messageType => text().withDefault(const Constant('text'))();

  TextColumn get mediaPath => text().nullable()();

  TextColumn get mediaThumbnailPath => text().nullable()();

  TextColumn get fileName => text().nullable()();

  IntColumn get fileSize => integer().nullable()();

  TextColumn get mimeType => text().nullable()();

  IntColumn get durationSeconds => integer().nullable()();

  IntColumn get width => integer().nullable()();

  IntColumn get height => integer().nullable()();

  /// Mirrors [MessageSendStatus]: `'sent' | 'uploading' | 'failed'`.
  TextColumn get sendStatus => text().withDefault(const Constant('sent'))();

  /// Client-only: on-device path for a message this device sent, so it
  /// renders instantly without waiting on a network round trip.
  TextColumn get localFilePath => text().nullable()();

  TextColumn get localThumbnailPath => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
