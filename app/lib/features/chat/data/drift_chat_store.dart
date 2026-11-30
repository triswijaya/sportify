import 'package:drift/drift.dart';

import '../../../core/local/app_database.dart';
import '../../open_play/data/game_message.dart';
import 'chat_models.dart';
import 'chat_store.dart';

/// The [ChatStore] kept in SQLite, so it survives the app being closed.
///
/// Drift hands back times as local time; they are converted to UTC on the way out, as
/// everything else in the app (the API, the tests) uses UTC.
class DriftChatStore implements ChatStore {
  DriftChatStore(this._db);

  final AppDatabase _db;

  @override
  Future<void> cacheMessages(String ownerId, String otherId, List<Message> messages) {
    return _db.transaction(() async {
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(_db.cachedMessages, [
          for (final m in messages)
            CachedMessagesCompanion.insert(
              ownerId: ownerId,
              otherId: otherId,
              id: m.id,
              seq: m.seq,
              senderId: m.senderId,
              clientId: m.clientId,
              body: m.body,
              createdAt: m.createdAt,
            ),
        ]);
      });
      // Keep only the latest messageLimit: find the seq just below them and drop it and everything older.
      final cutoff =
          await (_db.select(_db.cachedMessages)
                ..where((t) => t.ownerId.equals(ownerId) & t.otherId.equals(otherId))
                ..orderBy([(t) => OrderingTerm.desc(t.seq)])
                ..limit(1, offset: ChatStore.messageLimit))
              .getSingleOrNull();
      if (cutoff != null) {
        await (_db.delete(_db.cachedMessages)..where(
              (t) => t.ownerId.equals(ownerId) & t.otherId.equals(otherId) & t.seq.isSmallerOrEqualValue(cutoff.seq),
            ))
            .go();
      }
    });
  }

  @override
  Future<List<Message>> cachedMessages(String ownerId, String otherId) async {
    final rows =
        await (_db.select(_db.cachedMessages)
              ..where((t) => t.ownerId.equals(ownerId) & t.otherId.equals(otherId))
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get();
    return [
      for (final r in rows)
        Message(
          id: r.id,
          seq: r.seq,
          senderId: r.senderId,
          body: r.body,
          createdAt: r.createdAt.toUtc(),
          clientId: r.clientId,
        ),
    ];
  }

  @override
  Future<void> cacheGameMessages(String ownerId, String gameId, List<GameMessage> messages) {
    return _db.transaction(() async {
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(_db.cachedGameMessages, [
          for (final m in messages)
            CachedGameMessagesCompanion.insert(
              ownerId: ownerId,
              gameId: gameId,
              id: m.id,
              seq: m.seq,
              senderId: m.senderId,
              senderName: Value(m.senderName),
              clientId: m.clientId,
              body: m.body,
              createdAt: m.createdAt,
            ),
        ]);
      });
      // Keep only the latest messageLimit: find the seq just below them and drop it and everything older.
      final cutoff =
          await (_db.select(_db.cachedGameMessages)
                ..where((t) => t.ownerId.equals(ownerId) & t.gameId.equals(gameId))
                ..orderBy([(t) => OrderingTerm.desc(t.seq)])
                ..limit(1, offset: ChatStore.messageLimit))
              .getSingleOrNull();
      if (cutoff != null) {
        await (_db.delete(_db.cachedGameMessages)..where(
              (t) => t.ownerId.equals(ownerId) & t.gameId.equals(gameId) & t.seq.isSmallerOrEqualValue(cutoff.seq),
            ))
            .go();
      }
    });
  }

  @override
  Future<List<GameMessage>> cachedGameMessages(String ownerId, String gameId) async {
    final rows =
        await (_db.select(_db.cachedGameMessages)
              ..where((t) => t.ownerId.equals(ownerId) & t.gameId.equals(gameId))
              ..orderBy([(t) => OrderingTerm.asc(t.seq)]))
            .get();
    return [
      for (final r in rows)
        GameMessage(
          id: r.id,
          seq: r.seq,
          senderId: r.senderId,
          senderName: r.senderName,
          body: r.body,
          createdAt: r.createdAt.toUtc(),
          clientId: r.clientId,
        ),
    ];
  }

  @override
  Future<void> cacheConversations(String ownerId, List<Conversation> conversations) {
    return _db.transaction(() async {
      await (_db.delete(_db.cachedConversations)..where((t) => t.ownerId.equals(ownerId))).go();
      await _db.batch((batch) {
        batch.insertAll(_db.cachedConversations, [
          for (final (i, c) in conversations.indexed)
            CachedConversationsCompanion.insert(
              ownerId: ownerId,
              otherId: c.otherId,
              position: i,
              username: c.username,
              displayName: c.displayName,
              matchedAt: c.matchedAt,
              lastBody: Value(c.lastBody),
              lastAt: Value(c.lastAt),
              lastSenderId: Value(c.lastSenderId),
            ),
        ]);
      });
    });
  }

  @override
  Future<List<Conversation>> cachedConversations(String ownerId) async {
    final rows =
        await (_db.select(_db.cachedConversations)
              ..where((t) => t.ownerId.equals(ownerId))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
    return [
      for (final r in rows)
        Conversation(
          otherId: r.otherId,
          username: r.username,
          displayName: r.displayName,
          matchedAt: r.matchedAt.toUtc(),
          lastBody: r.lastBody,
          lastAt: r.lastAt?.toUtc(),
          lastSenderId: r.lastSenderId,
        ),
    ];
  }

  @override
  Future<void> enqueue(String ownerId, OutboxEntry entry) async {
    // insertOrIgnore: the same client id twice keeps the first entry, in its first place.
    await _db
        .into(_db.outboxEntries)
        .insert(
          OutboxEntriesCompanion.insert(
            ownerId: ownerId,
            clientId: entry.clientId,
            otherId: entry.otherId,
            body: entry.body,
            createdAt: entry.createdAt,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  @override
  Future<List<OutboxEntry>> outbox(String ownerId, {String? otherId}) async {
    final rows =
        await (_db.select(_db.outboxEntries)
              ..where(
                (t) => t.ownerId.equals(ownerId) & (otherId == null ? const Constant(true) : t.otherId.equals(otherId)),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.id)]))
            .get();
    return [
      for (final r in rows)
        OutboxEntry(
          clientId: r.clientId,
          otherId: r.otherId,
          body: r.body,
          createdAt: r.createdAt.toUtc(),
          status: OutboxStatus.values.byName(r.status),
          failure: r.failure,
          attempts: r.attempts,
        ),
    ];
  }

  @override
  Future<void> removeFromOutbox(String ownerId, String clientId) =>
      (_db.delete(_db.outboxEntries)..where((t) => t.ownerId.equals(ownerId) & t.clientId.equals(clientId))).go();

  @override
  Future<void> markAttempt(String ownerId, String clientId) => _db.customUpdate(
    'UPDATE outbox_entries SET attempts = attempts + 1 WHERE owner_id = ? AND client_id = ?',
    variables: [Variable.withString(ownerId), Variable.withString(clientId)],
    updates: {_db.outboxEntries},
  );

  @override
  Future<void> markOutboxFailed(String ownerId, String clientId, String reason) =>
      (_db.update(_db.outboxEntries)..where((t) => t.ownerId.equals(ownerId) & t.clientId.equals(clientId))).write(
        OutboxEntriesCompanion(status: Value(OutboxStatus.failed.name), failure: Value(reason)),
      );

  @override
  Future<void> clearOwner(String ownerId) {
    return _db.transaction(() async {
      await (_db.delete(_db.cachedMessages)..where((t) => t.ownerId.equals(ownerId))).go();
      await (_db.delete(_db.cachedGameMessages)..where((t) => t.ownerId.equals(ownerId))).go();
      await (_db.delete(_db.cachedConversations)..where((t) => t.ownerId.equals(ownerId))).go();
      await (_db.delete(_db.outboxEntries)..where((t) => t.ownerId.equals(ownerId))).go();
    });
  }
}
