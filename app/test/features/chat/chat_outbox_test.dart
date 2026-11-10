import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/chat/data/chat_outbox.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';

import '../../support/fake_chat_repository.dart';

void main() {
  late FakeChatRepository repo;
  late MemoryChatStore store;
  late String? owner;
  late List<OutboxEvent> events;
  late List<ChatOutbox> created;

  /// An outbox for the current [owner], with a retry delay short enough to wait for in a test.
  ChatOutbox makeOutbox({Duration delay = const Duration(milliseconds: 20)}) {
    final outbox = ChatOutbox(repo: repo, store: store, ownerId: () => owner, retryDelay: (_) => delay);
    created.add(outbox);
    return outbox;
  }

  late ChatOutbox outbox;
  final at = DateTime.utc(2026, 11, 10, 9);

  setUp(() {
    repo = FakeChatRepository();
    store = MemoryChatStore();
    owner = 'me';
    events = [];
    created = [];
    outbox = makeOutbox();
    outbox.events.listen(events.add);
  });

  tearDown(() {
    for (final o in created) {
      o.dispose();
    }
  });

  Future<void> wait([int ms = 80]) => Future<void>.delayed(Duration(milliseconds: ms));

  group('sending', () {
    test('a message that goes through is removed from the outbox and reported as sent', () async {
      await outbox.send('them', 'Hello', 'c1', at);

      expect(repo.sent.single, (to: 'them', body: 'Hello', clientId: 'c1'));
      expect(await store.outbox('me'), isEmpty);
      final sent = events.single as OutboxSent;
      expect(sent.clientId, 'c1');
      expect(sent.message.body, 'Hello');
    });

    test('the message is saved before the server is asked, so closing the app mid-send loses nothing', () async {
      repo.hold = Completer<void>();
      final pending = outbox.send('them', 'Hello', 'c1', at);
      await wait(10);

      expect((await store.outbox('me')).single.clientId, 'c1'); // already on disk, answer not yet in
      repo.hold!.complete();
      await pending;
      expect(await store.outbox('me'), isEmpty);
    });
  });

  group('when the connection drops', () {
    test('the message stays queued and is reported as deferred', () async {
      repo.sendError = StateError('offline');
      await outbox.send('them', 'Hello', 'c1', at);

      final queued = (await store.outbox('me')).single;
      expect(queued.status, OutboxStatus.queued);
      expect(queued.attempts, 1);
      expect(events.single, isA<OutboxDeferred>());
    });

    test('it is sent again by itself, with the same client id, and then reported as sent', () async {
      repo.sendError = StateError('offline');
      await outbox.send('them', 'Hello', 'c1', at);

      repo.sendError = null; // the connection is back
      await wait();

      expect(repo.sent.map((s) => s.clientId), ['c1', 'c1']); // the same id: the server stores it once
      expect(events.whereType<OutboxSent>().single.clientId, 'c1');
      expect(await store.outbox('me'), isEmpty);
    });

    test('messages are sent in the order they were written, none overtaking another', () async {
      repo.sendError = StateError('offline');
      await outbox.send('them', 'one', 'c1', at);
      await outbox.send('them', 'two', 'c2', at);
      await outbox.send('them', 'three', 'c3', at);
      // While the connection was down only the first message was ever tried: two and three never overtook it.
      expect(repo.sent.map((s) => s.body).toSet(), {'one'});
      final triesWhileDown = repo.sent.length;

      repo.sendError = null;
      await wait();

      expect(repo.sent.map((s) => s.body).skip(triesWhileDown), ['one', 'two', 'three']);
      expect(await store.outbox('me'), isEmpty);
    });

    test('the messages held back behind the failed one are reported as waiting too', () async {
      repo.sendError = StateError('offline');
      await outbox.send('them', 'one', 'c1', at);
      await outbox.send('them', 'two', 'c2', at);
      await outbox.send('them', 'three', 'c3', at);
      await pumpEventQueue();

      // "two" and "three" were never tried, but the screen must still know they are waiting.
      final deferred = events.whereType<OutboxDeferred>().map((e) => e.clientId).toSet();
      expect(deferred, {'c1', 'c2', 'c3'});
      // Not trying them does not count as a failed attempt.
      expect((await store.outbox('me')).map((e) => e.attempts).skip(1), everyElement(0));
    });

    test('kick() tries at once instead of waiting for the next retry', () async {
      final slow = makeOutbox(delay: const Duration(hours: 1));
      repo.sendError = StateError('offline');
      await slow.send('them', 'Hello', 'c1', at);

      repo.sendError = null;
      slow.kick();
      await wait(40);

      expect(repo.sent, hasLength(2));
      expect(await store.outbox('me'), isEmpty);
    });

    test('keeps trying: the delay grows and the messages are never dropped', () async {
      repo.sendError = StateError('offline');
      await outbox.send('them', 'Hello', 'c1', at);
      await wait(150);

      expect(repo.sent.length, greaterThan(2)); // several tries, still failing
      expect((await store.outbox('me')).single.status, OutboxStatus.queued);
    });
  });

  group('when the server refuses', () {
    test('a refusal that cannot be fixed is reported, marked failed, and never retried', () async {
      repo.sendError = const ChatFailure(ChatFailureKind.notMatched, 'You can only message someone you matched with.');
      await outbox.send('them', 'Hello', 'c1', at);
      await wait();

      final refused = events.single as OutboxRefused;
      expect(refused.reason, 'You can only message someone you matched with.');
      expect(repo.sent, hasLength(1)); // not tried again
      final saved = (await store.outbox('me')).single;
      expect(saved.status, OutboxStatus.failed);
      expect(saved.failure, 'You can only message someone you matched with.');
    });

    test('one refused message does not hold up the ones after it', () async {
      repo.sendError = const ChatFailure(ChatFailureKind.invalidMessage, 'Messages must be 1 to 2,000 characters.');
      await outbox.send('them', 'bad', 'c1', at);

      repo.sendError = null;
      await outbox.send('them', 'good', 'c2', at);
      await pumpEventQueue(); // events reach listeners a moment after the call returns

      expect(events.whereType<OutboxSent>().single.clientId, 'c2');
    });

    test('a server error that keeps coming back stops blocking the queue after a few tries', () async {
      repo.sendError = const ChatFailure(ChatFailureKind.unknown, 'Not sent. Check your connection.');
      await outbox.send('them', 'poison', 'c1', at);
      await wait(300);

      expect(events.whereType<OutboxRefused>(), hasLength(1));
      expect(repo.sent.length, ChatOutbox.maxServerErrors);
      expect((await store.outbox('me')).single.status, OutboxStatus.failed);
    });
  });

  group('after the app was closed and opened again', () {
    test('a new outbox sends what the old one left behind', () async {
      repo.sendError = StateError('offline');
      await outbox.send('them', 'written offline', 'c1', at);
      outbox.dispose(); // the app is closed

      repo.sendError = null; // later, the app is opened again
      final reopened = makeOutbox();
      final reopenedEvents = <OutboxEvent>[];
      reopened.events.listen(reopenedEvents.add);
      await reopened.flush();
      await pumpEventQueue();

      expect(repo.sent.map((s) => s.body), ['written offline', 'written offline']);
      expect(reopenedEvents.whereType<OutboxSent>().single.clientId, 'c1');
      expect(await store.outbox('me'), isEmpty);
    });

    test('a message that was refused before is not sent again', () async {
      repo.sendError = const ChatFailure(ChatFailureKind.notMatched, 'no');
      await outbox.send('them', 'Hello', 'c1', at);
      outbox.dispose();

      repo.sendError = null;
      await makeOutbox().flush();

      expect(repo.sent, hasLength(1));
    });
  });

  group('who the messages belong to', () {
    test('only the signed-in user\'s messages are sent', () async {
      await store.enqueue(
        'someone-else',
        OutboxEntry(clientId: 'theirs', otherId: 'x', body: 'not mine', createdAt: at),
      );
      await outbox.send('them', 'mine', 'c1', at);

      expect(repo.sent.map((s) => s.clientId), ['c1']);
      expect((await store.outbox('someone-else')).single.clientId, 'theirs'); // untouched
    });

    test('nothing is sent while nobody is signed in', () async {
      repo.sendError = StateError('offline');
      await outbox.send('them', 'Hello', 'c1', at);
      owner = null;
      repo.sendError = null;
      await outbox.flush();

      expect(repo.sent, hasLength(1)); // only the first try
    });
  });

  group('robustness', () {
    test('two flushes at the same time send each message once', () async {
      await store.enqueue('me', OutboxEntry(clientId: 'c1', otherId: 'them', body: 'Hello', createdAt: at));
      repo.hold = Completer<void>();
      final first = outbox.flush();
      final second = outbox.flush();
      await wait(10);
      repo.hold!.complete();
      await Future.wait([first, second]);

      expect(repo.sent, hasLength(1));
    });

    test('after dispose nothing is sent any more', () async {
      repo.sendError = StateError('offline');
      await outbox.send('them', 'Hello', 'c1', at);
      outbox.dispose();
      repo.sendError = null;
      await wait();

      expect(repo.sent, hasLength(1));
    });

    test('the retry delay grows with each failure and stops at a minute', () {
      final delays = [for (var i = 1; i <= 8; i++) ChatOutbox.defaultRetryDelay(i).inSeconds];
      expect(delays, [2, 4, 8, 16, 32, 60, 60, 60]);
    });
  });
}
