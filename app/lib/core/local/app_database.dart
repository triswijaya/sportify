import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// Messages written on this device that the server has not confirmed yet. They are
/// sent in `id` order, which is the order the person wrote them.
// The generated row class is named OutboxRow so it does not clash with the OutboxEntry of the chat feature.
@DataClassName('OutboxRow')
class OutboxEntries extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The signed-in user. Every row is scoped to one, so another account on the same
  /// device never sees or sends someone else's messages.
  TextColumn get ownerId => text()();
  TextColumn get clientId => text()();
  TextColumn get otherId => text()();
  TextColumn get body => text()();
  DateTimeColumn get createdAt => dateTime()();

  /// 'queued' is waiting for the network; 'failed' was refused and will not be retried.
  TextColumn get status => text().withDefault(const Constant('queued'))();
  TextColumn get failure => text().nullable()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {ownerId, clientId},
  ];
}

/// Messages as the server stored them, kept so a conversation opens at once and can
/// be read offline.
class CachedMessages extends Table {
  TextColumn get ownerId => text()();
  TextColumn get otherId => text()();
  TextColumn get id => text()();
  IntColumn get seq => integer()();
  TextColumn get senderId => text()();
  TextColumn get clientId => text()();
  TextColumn get body => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {ownerId, senderId, clientId};
}

/// Game chat messages as the server stored them, so a game's chat opens at once and can be read offline.
class CachedGameMessages extends Table {
  TextColumn get ownerId => text()();
  TextColumn get gameId => text()();
  TextColumn get id => text()();
  IntColumn get seq => integer()();
  TextColumn get senderId => text()();

  /// Kept so names show offline too.
  TextColumn get senderName => text().nullable()();
  TextColumn get clientId => text()();
  TextColumn get body => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {ownerId, senderId, clientId};
}

/// The chat list as last seen.
class CachedConversations extends Table {
  TextColumn get ownerId => text()();
  TextColumn get otherId => text()();

  /// The place in the list as it was saved; SQLite does not promise any row order of its own.
  IntColumn get position => integer()();
  TextColumn get username => text()();
  TextColumn get displayName => text()();
  DateTimeColumn get matchedAt => dateTime()();
  TextColumn get lastBody => text().nullable()();
  DateTimeColumn get lastAt => dateTime().nullable()();
  TextColumn get lastSenderId => text().nullable()();

  @override
  Set<Column> get primaryKey => {ownerId, otherId};
}

@DriftDatabase(tables: [OutboxEntries, CachedMessages, CachedGameMessages, CachedConversations])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// 1: outbox, saved messages and chat list. 2: saved game chat messages.
  /// A change needs a step in [migration] that keeps what people already have on their phones.
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(cachedGameMessages);
    },
  );
}
