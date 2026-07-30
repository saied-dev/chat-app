import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// The app's local-first database. One shared instance for the whole
/// app ([AppDatabase.instance]) — every cubit reads/writes through it
/// instead of holding its own in-memory copy of anything.
@DriftDatabase(tables: [LocalRooms, LocalProfiles, LocalMessages])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Exposed for tests that want an isolated in-memory instance instead.
  AppDatabase.withExecutor(super.executor);

  static AppDatabase? _instance;

  static AppDatabase get instance => _instance ??= AppDatabase();

  // Bump this on every change to any Table in tables.dart — Drift only
  // runs a migration (below) when this goes up. Forgetting to bump it is
  // exactly what caused "table local_profiles has no column named
  // username": the on-disk database was created under version 1's
  // (older, narrower) schema and Drift had no reason to touch it again.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (m) => m.createAll(),
      onUpgrade: (m, from, to) async {
        // Everything in this database is a cache of server data —
        // Supabase remains the source of truth, and every table here
        // gets fully repopulated on the next successful sync. So rather
        // than hand-writing an ALTER TABLE migration for every column
        // tweak while this is still under active development, just drop
        // and recreate the schema; the next sync fills it back in
        // exactly like a fresh install would.
        for (final table in allTables) {
          await m.deleteTable(table.actualTableName);
        }
        await m.createAll();
      },
    );
  }

  static QueryExecutor _openConnection() {
    // `drift_flutter`'s helper picks the right backend per platform:
    // native SQLite via sqlite3_flutter_libs, and on web, sqlite3
    // compiled to WASM running in a worker (backed by OPFS/IndexedDB).
    // Needs sqlite3.wasm + drift_worker.js present under web/ to run in
    // a browser.
    return driftDatabase(
      name: 'chat_app_db',
      web: DriftWebOptions(sqlite3Wasm: Uri.parse('sqlite3.wasm'), driftWorker: Uri.parse('drift_worker.js')),
    );
  }

  // ---------------------------------------------------------------------
  // Rooms
  // ---------------------------------------------------------------------

  /// Makes sure a stub row exists for [roomId] so `LocalMessages.roomId`'s
  /// foreign key is always satisfiable, even before a fuller Rooms sync
  /// exists. Cheap and idempotent — safe to call every time a chat
  /// screen opens. Because this uses a minimal companion (only `id`/
  /// `otherUserId`/`createdAt` set), it never clobbers pin/mute/archive
  /// state or a cached preview a full [RoomCubit] sync already wrote —
  /// `insertOnConflictUpdate` only touches columns you explicitly set.
  Future<void> ensureRoomStub(String roomId, {String? otherUserId}) {
    return into(
      localRooms,
    ).insertOnConflictUpdate(LocalRoomsCompanion.insert(id: roomId, otherUserId: Value(otherUserId), createdAt: Value(DateTime.now())));
  }

  /// One-shot read — used to paint the chat list from cache immediately
  /// on [RoomCubit.initializeRooms], before the network subscription has
  /// had a chance to connect.
  Future<List<LocalRoom>> getRoomsOnce() => select(localRooms).get();

  Future<void> upsertRoomSnapshot(LocalRoomsCompanion row) => into(localRooms).insertOnConflictUpdate(row);

  Future<void> upsertRoomSnapshots(Iterable<LocalRoomsCompanion> rows) {
    if (rows.isEmpty) return Future.value();
    return batch((b) => b.insertAllOnConflictUpdate(localRooms, rows.toList()));
  }

  /// Removes a room and its cached messages together (in that order, to
  /// satisfy `LocalMessages.roomId`'s foreign key) — used when the
  /// signed-in user removes a conversation from their own chat list.
  Future<void> deleteRoom(String id) {
    return transaction(() async {
      await (delete(localMessages)..where((m) => m.roomId.equals(id))).go();
      await (delete(localRooms)..where((r) => r.id.equals(id))).go();
    });
  }

  // ---------------------------------------------------------------------
  // Profiles
  // ---------------------------------------------------------------------

  Stream<List<LocalProfile>> watchProfiles() => select(localProfiles).watch();

  Future<LocalProfile?> getProfileOnce(String id) => (select(localProfiles)..where((p) => p.id.equals(id))).getSingleOrNull();

  Future<void> upsertProfile(LocalProfilesCompanion row) => into(localProfiles).insertOnConflictUpdate(row);

  Future<void> upsertProfiles(Iterable<LocalProfilesCompanion> rows) {
    if (rows.isEmpty) return Future.value();
    return batch((b) => b.insertAllOnConflictUpdate(localProfiles, rows.toList()));
  }

  // ---------------------------------------------------------------------
  // Messages
  // ---------------------------------------------------------------------

  /// Reactive, newest-first (matches the `reverse: true` ListView in
  /// chat_page.dart). This is the *only* thing [ChatCubit] listens to for
  /// `state.messages` — it re-emits automatically on any insert, update,
  /// or delete affecting this room, with no manual diffing involved.
  Stream<List<LocalMessage>> watchMessages(String roomId) {
    return (select(localMessages)
          ..where((m) => m.roomId.equals(roomId))
          ..orderBy([(m) => OrderingTerm.desc(m.createdAt)]))
        .watch();
  }

  Future<List<LocalMessage>> getMessages(String roomId) {
    return (select(localMessages)
          ..where((m) => m.roomId.equals(roomId))
          ..orderBy([(m) => OrderingTerm.desc(m.createdAt)]))
        .get();
  }

  Future<LocalMessage?> getMessage(String id) => (select(localMessages)..where((m) => m.id.equals(id))).getSingleOrNull();

  Future<void> upsertMessage(LocalMessagesCompanion row) => into(localMessages).insertOnConflictUpdate(row);

  Future<void> upsertMessages(Iterable<LocalMessagesCompanion> rows) {
    if (rows.isEmpty) return Future.value();
    return batch((b) => b.insertAllOnConflictUpdate(localMessages, rows.toList()));
  }

  Future<void> deleteMessage(String id) => (delete(localMessages)..where((m) => m.id.equals(id))).go();

  /// Drops locally-cached rows that are confirmed-sent (`sendStatus =
  /// 'sent'`) but no longer present in the latest server snapshot for
  /// [roomId] — i.e. someone deleted them server-side. Deliberately
  /// scoped to `sent` rows only: a message this device just wrote with
  /// status `uploading` (or `failed`) hasn't reached the server yet, so
  /// it's expected to be "missing" from a server snapshot and must NOT
  /// be swept away by this.
  Future<void> reconcileSentMessages(String roomId, Set<String> serverIds) {
    final query = delete(localMessages)..where((m) => m.roomId.equals(roomId) & m.sendStatus.equals('sent') & m.id.isNotIn(serverIds));
    return query.go();
  }
}
