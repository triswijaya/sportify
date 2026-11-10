import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/local/app_database.dart';
import 'package:sportify/features/chat/data/chat_models.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/data/drift_chat_store.dart';

/// The same rules are checked against both stores: the in-memory one (used on the web
/// and in tests) and the SQLite one (used on phones), so they cannot drift apart.
void main() {
  final stores = <String, ChatStore Function()>{
    'in memory': MemoryChatStore.new,
    'SQLite (Drift)': () {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      return DriftChatStore(db);
    },
  };

  Message msg(int seq, {String sender = 'them', String? clientId, String body = 'text'}) => Message(
    id: 'id-$seq',
    seq: seq,
    senderId: sender,
    body: body,
    createdAt: DateTime.utc(2026, 11, 10, 9, 0, seq % 60),
    clientId: clientId ?? 'c-$seq',
  );

  OutboxEntry entry(String clientId, {String other = 'them', String body = 'hello'}) =>
      OutboxEntry(clientId: clientId, otherId: other, body: body, createdAt: DateTime.utc(2026, 11, 10, 9));

  Conversation convo(String other, {String? last}) => Conversation(
    otherId: other,
    username: 'user_$other',
    displayName: other.toUpperCase(),
    matchedAt: DateTime.utc(2026, 11, 9),
    lastBody: last,
    lastAt: last == null ? null : DateTime.utc(2026, 11, 10),
    lastSenderId: last == null ? null : other,
  );

  for (final MapEntry(key: name, value: make) in stores.entries) {
    group(name, () {
      late ChatStore store;
      setUp(() => store = make());

      group('cached messages', () {
        test('come back oldest first, whatever order they were saved in', () async {
          await store.cacheMessages('me', 'them', [msg(3), msg(1), msg(2)]);
          expect((await store.cachedMessages('me', 'them')).map((m) => m.seq), [1, 2, 3]);
        });

        test('saving the same message again updates it instead of duplicating it', () async {
          await store.cacheMessages('me', 'them', [msg(1, body: 'first version')]);
          await store.cacheMessages('me', 'them', [msg(1, body: 'second version'), msg(2)]);

          final cached = await store.cachedMessages('me', 'them');
          expect(cached.map((m) => m.body), ['second version', 'text']);
        });

        test('are kept per conversation and per user', () async {
          await store.cacheMessages('me', 'them', [msg(1)]);
          await store.cacheMessages('me', 'other', [msg(2)]);
          await store.cacheMessages('someone-else', 'them', [msg(3)]);

          expect((await store.cachedMessages('me', 'them')).map((m) => m.seq), [1]);
          expect((await store.cachedMessages('me', 'other')).map((m) => m.seq), [2]);
          expect((await store.cachedMessages('someone-else', 'them')).map((m) => m.seq), [3]);
        });

        test('only the latest ${ChatStore.messageLimit} per conversation are kept', () async {
          await store.cacheMessages('me', 'them', [for (var i = 1; i <= ChatStore.messageLimit + 5; i++) msg(i)]);

          final cached = await store.cachedMessages('me', 'them');
          expect(cached, hasLength(ChatStore.messageLimit));
          expect(cached.first.seq, 6); // the 5 oldest were dropped
          expect(cached.last.seq, ChatStore.messageLimit + 5);
        });

        test('nothing cached reads as an empty list', () async {
          expect(await store.cachedMessages('me', 'them'), isEmpty);
        });
      });

      group('cached conversations', () {
        test('are replaced as a whole by the next save', () async {
          await store.cacheConversations('me', [convo('a'), convo('b')]);
          await store.cacheConversations('me', [convo('c', last: 'Hi')]);

          final cached = await store.cachedConversations('me');
          expect(cached.map((c) => c.otherId), ['c']);
          expect(cached.single.lastBody, 'Hi');
        });

        test('keep the order they were saved in and are kept per user', () async {
          await store.cacheConversations('me', [convo('b'), convo('a')]);
          await store.cacheConversations('someone-else', [convo('z')]);

          expect((await store.cachedConversations('me')).map((c) => c.otherId), ['b', 'a']);
          expect((await store.cachedConversations('someone-else')).map((c) => c.otherId), ['z']);
        });
      });

      group('outbox', () {
        test('lists entries in the order they were written', () async {
          await store.enqueue('me', entry('one'));
          await store.enqueue('me', entry('two'));
          await store.enqueue('me', entry('three'));

          expect((await store.outbox('me')).map((e) => e.clientId), ['one', 'two', 'three']);
        });

        test('a new entry is queued, with no attempts and no failure', () async {
          await store.enqueue('me', entry('one'));
          final saved = (await store.outbox('me')).single;

          expect(saved.status, OutboxStatus.queued);
          expect(saved.attempts, 0);
          expect(saved.failure, isNull);
          expect(saved.body, 'hello');
          expect(saved.createdAt, DateTime.utc(2026, 11, 10, 9));
        });

        test('can be limited to one conversation', () async {
          await store.enqueue('me', entry('one', other: 'a'));
          await store.enqueue('me', entry('two', other: 'b'));

          expect((await store.outbox('me', otherId: 'b')).map((e) => e.clientId), ['two']);
        });

        test('queuing the same client id twice keeps one entry, in its first place', () async {
          await store.enqueue('me', entry('one'));
          await store.enqueue('me', entry('two'));
          await store.enqueue('me', entry('one', body: 'again'));

          final list = await store.outbox('me');
          expect(list.map((e) => e.clientId), ['one', 'two']);
          expect(list.first.body, 'hello');
        });

        test('an entry can be removed once it was sent', () async {
          await store.enqueue('me', entry('one'));
          await store.enqueue('me', entry('two'));
          await store.removeFromOutbox('me', 'one');

          expect((await store.outbox('me')).map((e) => e.clientId), ['two']);
        });

        test('counts the attempts made', () async {
          await store.enqueue('me', entry('one'));
          await store.markAttempt('me', 'one');
          await store.markAttempt('me', 'one');

          expect((await store.outbox('me')).single.attempts, 2);
        });

        test('an entry that was refused is marked failed, with the reason', () async {
          await store.enqueue('me', entry('one'));
          await store.markOutboxFailed('me', 'one', 'You can only message someone you matched with.');

          final saved = (await store.outbox('me')).single;
          expect(saved.status, OutboxStatus.failed);
          expect(saved.failure, 'You can only message someone you matched with.');
        });

        test('is private to each user', () async {
          await store.enqueue('me', entry('mine'));
          await store.enqueue('someone-else', entry('theirs'));

          expect((await store.outbox('me')).map((e) => e.clientId), ['mine']);
          await store.removeFromOutbox('someone-else', 'mine'); // not theirs to remove
          expect((await store.outbox('me')).map((e) => e.clientId), ['mine']);
        });
      });

      test('clearing a user removes their messages, chats and outbox, and nobody else\'s', () async {
        for (final owner in ['me', 'someone-else']) {
          await store.cacheMessages(owner, 'them', [msg(1)]);
          await store.cacheConversations(owner, [convo('a')]);
          await store.enqueue(owner, entry('c-$owner'));
        }
        await store.clearOwner('me');

        expect(await store.cachedMessages('me', 'them'), isEmpty);
        expect(await store.cachedConversations('me'), isEmpty);
        expect(await store.outbox('me'), isEmpty);
        expect(await store.cachedMessages('someone-else', 'them'), hasLength(1));
        expect(await store.cachedConversations('someone-else'), hasLength(1));
        expect(await store.outbox('someone-else'), hasLength(1));
      });
    });
  }

  // What the outbox is for: a message written while offline is still there after the
  // app is closed and opened again. That needs a database file, not memory.
  test('SQLite keeps the outbox and the cache after the database is closed and opened again', () async {
    final dir = Directory.systemTemp.createTempSync('sportify_store_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/app.sqlite');

    final first = AppDatabase(NativeDatabase(file));
    final firstStore = DriftChatStore(first);
    await firstStore.enqueue('me', entry('written-offline', body: 'see you there'));
    await firstStore.cacheMessages('me', 'them', [msg(1, body: 'earlier message')]);
    await first.close(); // the app is closed

    final second = AppDatabase(NativeDatabase(file)); // the app is opened again
    addTearDown(second.close);
    final secondStore = DriftChatStore(second);

    final outbox = await secondStore.outbox('me');
    expect(outbox.single.clientId, 'written-offline');
    expect(outbox.single.body, 'see you there');
    expect((await secondStore.cachedMessages('me', 'them')).single.body, 'earlier message');
  });
}
