import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_outbox.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_controller.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/fake_chat_repository.dart';

void main() {
  const other = 'them';
  late FakeChatRepository repo;
  late MemoryChatStore store;
  var retryDelay = const Duration(milliseconds: 20);

  /// Opens the conversation the way the app does. Opening it again with the same [repo]
  /// and [store] is the app being closed and opened again.
  ProviderContainer open() {
    final container = ProviderContainer(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repo),
        chatStoreProvider.overrideWithValue(store),
        chatOutboxProvider.overrideWith((ref) {
          final outbox = ChatOutbox(repo: repo, store: store, ownerId: () => 'me', retryDelay: (_) => retryDelay);
          ref.onDispose(outbox.dispose);
          return outbox;
        }),
        currentUserIdProvider.overrideWithValue('me'),
        // Predictable client ids: cid-1, cid-2, ...
        clientIdGeneratorProvider.overrideWithValue(() => 'cid-${++_ids}'),
      ],
    );
    addTearDown(container.dispose);
    container.listen(chatControllerProvider(other), (_, _) {}); // it auto-disposes; keep it alive
    return container;
  }

  late ProviderContainer container;
  Future<void> start() async {
    container = open();
    await pumpEventQueue();
  }

  ChatController controller() => container.read(chatControllerProvider(other).notifier);
  ChatState state() => container.read(chatControllerProvider(other));
  List<(String, SendStatus)> shown() => state().messages.map((m) => (m.body, m.status)).toList();
  Future<void> wait([int ms = 90]) => Future<void>.delayed(Duration(milliseconds: ms));

  setUp(() {
    _ids = 0;
    repo = FakeChatRepository();
    store = MemoryChatStore();
    retryDelay = const Duration(milliseconds: 20);
  });

  test('newClientId makes distinct, well-formed version 4 UUIDs', () {
    final ids = {for (var i = 0; i < 50; i++) newClientId()};
    expect(ids, hasLength(50));
    for (final id in ids) {
      expect(id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    }
  });

  group('history', () {
    test('loads the conversation in order and marks who wrote what', () async {
      repo.history[other] = [mine(1, 'Hi'), theirs(2, 'Hello'), mine(3, 'Saturday?')];
      await start();

      expect(state().loading, isFalse);
      expect(shown(), [('Hi', SendStatus.sent), ('Hello', SendStatus.sent), ('Saturday?', SendStatus.sent)]);
      expect(state().messages.map((m) => m.mine), [true, false, true]);
    });

    test('an empty conversation is just empty', () async {
      await start();
      expect(state().messages, isEmpty);
      expect(state().error, isNull);
      expect(state().offline, isFalse);
    });

    test('a failed load with nothing saved is reported and can be retried', () async {
      repo.fetchError = StateError('offline');
      await start();
      expect(state().error, isNotNull);

      repo
        ..fetchError = null
        ..history[other] = [theirs(1, 'Hello')];
      await controller().reload();
      expect(state().error, isNull);
      expect(shown(), [('Hello', SendStatus.sent)]);
    });
  });

  group('saved messages', () {
    test('what was saved on the device shows at once, before the server answers', () async {
      await store.cacheMessages('me', other, [theirs(1, 'Saved earlier')]);
      repo.fetchHold = Completer<void>();
      await start();

      expect(shown(), [('Saved earlier', SendStatus.sent)]);
      expect(state().loading, isFalse); // not a spinner: there is something to read

      repo.fetchHold!.complete();
      await pumpEventQueue();
    });

    test('what the server sends is saved for next time', () async {
      repo.history[other] = [theirs(1, 'Hello'), mine(2, 'Hi')];
      await start();

      expect((await store.cachedMessages('me', other)).map((m) => m.body), ['Hello', 'Hi']);
    });

    test('a message that arrives live is saved too', () async {
      await start();
      repo.deliver(other, theirs(1, 'Live one'));
      await pumpEventQueue();

      expect((await store.cachedMessages('me', other)).single.body, 'Live one');
    });

    test('offline: saved messages stay on screen and the person is told they are saved ones', () async {
      await store.cacheMessages('me', other, [theirs(1, 'Saved earlier')]);
      repo.fetchError = StateError('offline');
      await start();

      expect(shown(), [('Saved earlier', SendStatus.sent)]);
      expect(state().offline, isTrue);
      expect(state().error, isNull); // not an error screen
    });

    test('back online, reloading clears the offline notice', () async {
      await store.cacheMessages('me', other, [theirs(1, 'Saved earlier')]);
      repo.fetchError = StateError('offline');
      await start();

      repo.fetchError = null;
      repo.history[other] = [theirs(1, 'Saved earlier'), theirs(2, 'New one')];
      await controller().reload();

      expect(state().offline, isFalse);
      expect(shown().map((m) => m.$1), ['Saved earlier', 'New one']);
    });
  });

  group('receiving', () {
    test('a message that arrives live is added', () async {
      await start();
      repo.deliver(other, theirs(1, 'Hello'));
      await pumpEventQueue();

      expect(shown(), [('Hello', SendStatus.sent)]);
    });

    test('the same message arriving twice (history and live) shows once', () async {
      repo.history[other] = [theirs(1, 'Hello')];
      await start();
      repo.deliver(other, theirs(1, 'Hello'));
      await pumpEventQueue();

      expect(shown(), [('Hello', SendStatus.sent)]);
    });

    test('messages are shown in seq order even when they arrive out of order', () async {
      await start();
      repo.deliver(other, theirs(3, 'third'));
      repo.deliver(other, theirs(2, 'second'));
      await pumpEventQueue();

      expect(shown().map((m) => m.$1), ['second', 'third']);
    });
  });

  group('sending is optimistic', () {
    test('the message shows at once as sending, then as sent', () async {
      await start();
      repo.hold = Completer<void>();

      final pending = controller().send('Hello');
      await pumpEventQueue();
      expect(shown(), [('Hello', SendStatus.sending)]);
      expect(state().messages.single.mine, isTrue);

      repo.hold!.complete();
      await pending;
      await pumpEventQueue();
      expect(shown(), [('Hello', SendStatus.sent)]);
      expect(state().messages.single.seq, 1000);
    });

    test('sends trimmed text with a client id of its own', () async {
      await start();
      await controller().send('  Hello  ');

      expect(repo.sent.single, (to: other, body: 'Hello', clientId: 'cid-1'));
    });

    test('an empty message is not sent', () async {
      await start();
      await controller().send('   ');

      expect(repo.sent, isEmpty);
      expect(state().messages, isEmpty);
    });

    test('the server echo of my own message does not add a second copy', () async {
      repo.echoSends = true;
      await start();
      await controller().send('Hello');
      await pumpEventQueue();

      expect(shown(), [('Hello', SendStatus.sent)]);
    });

    test('the echo can arrive before the send call returns', () async {
      await start();
      repo.hold = Completer<void>();
      final pending = controller().send('Hello');
      await pumpEventQueue();

      // The live stream is faster than the answer to the request.
      repo.deliver(other, mine(1000, 'Hello', clientId: 'cid-1'));
      await pumpEventQueue();
      expect(shown(), [('Hello', SendStatus.sent)]);

      repo.hold!.complete();
      await pending;
      await pumpEventQueue();
      expect(shown(), [('Hello', SendStatus.sent)]);
    });

    test('my messages keep their order while earlier ones are still sending', () async {
      repo.history[other] = [theirs(1, 'Hi')];
      await start();
      repo.hold = Completer<void>();

      unawaited(controller().send('one'));
      unawaited(controller().send('two'));
      await pumpEventQueue();

      expect(shown().map((m) => m.$1), ['Hi', 'one', 'two']);
      repo.hold!.complete();
      await pumpEventQueue();
    });
  });

  group('without a connection', () {
    test('the message stays on screen as waiting, and goes out by itself when the connection returns', () async {
      await start();
      repo.sendError = StateError('offline');
      await controller().send('Hello');
      await pumpEventQueue();
      expect(shown(), [('Hello', SendStatus.queued)]);

      repo.sendError = null; // the connection is back
      await wait();
      expect(shown(), [('Hello', SendStatus.sent)]);
    });

    test('every try uses the same client id, so the server stores the message once', () async {
      await start();
      repo.sendError = StateError('offline');
      await controller().send('Hello');
      repo.sendError = null;
      await wait();

      expect(repo.sent.map((s) => s.clientId).toSet(), {'cid-1'});
      expect(repo.storedCount, 1);
      expect(state().messages, hasLength(1));
    });

    test('a message the server took but whose answer was lost is not doubled by the retry', () async {
      await start();
      repo.sendError = StateError('connection dropped');
      repo.dropAnswer = true; // the server stores it, then the answer never arrives
      await controller().send('Hello');
      await pumpEventQueue();

      repo
        ..sendError = null
        ..dropAnswer = false;
      await wait();

      expect(repo.storedCount, 1); // one message on the server, however many tries
      expect(shown(), [('Hello', SendStatus.sent)]); // and one on screen
    });

    test('several messages written offline go out in the order they were written', () async {
      await start();
      repo.sendError = StateError('offline');
      await controller().send('one');
      await controller().send('two');
      await controller().send('three');
      await pumpEventQueue();
      expect(shown().map((m) => m.$2), everyElement(SendStatus.queued));

      final triesWhileDown = repo.sent.length;
      repo.sendError = null;
      await wait();

      expect(repo.sent.skip(triesWhileDown).map((s) => s.body), ['one', 'two', 'three']);
      expect(shown().map((m) => m.$1), ['one', 'two', 'three']);
      expect(shown().map((m) => m.$2), everyElement(SendStatus.sent));
    });

    test('a message that was waiting is still there when the app is closed and opened again', () async {
      await start();
      repo.sendError = StateError('offline');
      await controller().send('written offline');
      await pumpEventQueue();
      container.dispose(); // the app is closed

      repo.sendError = null; // later, it is opened again
      await start();
      expect(shown(), [('written offline', SendStatus.queued)]); // it did not disappear

      container.read(chatOutboxProvider).kick(); // what the app does when it starts
      await wait();
      expect(shown(), [('written offline', SendStatus.sent)]);
      expect(repo.storedCount, 1);
    });
  });

  group('when the server refuses', () {
    test('the message is marked failed with the reason and is not retried', () async {
      await start();
      repo.sendError = const ChatFailure(ChatFailureKind.notMatched, 'You can only message someone you matched with.');
      await controller().send('Hello');
      await wait();

      final message = state().messages.single;
      expect(message.status, SendStatus.failed);
      expect(message.failure, 'You can only message someone you matched with.');
      expect(repo.sent, hasLength(1));
    });

    test('a refused message can be discarded, and then it is gone for good', () async {
      await start();
      repo.sendError = const ChatFailure(ChatFailureKind.invalidMessage, 'Messages must be 1 to 2,000 characters.');
      await controller().send('Hello');
      await wait();

      await controller().discard('cid-1');
      expect(state().messages, isEmpty);
      expect(await store.outbox('me'), isEmpty);
    });

    test('only a refused message can be discarded; one still waiting stays', () async {
      await start();
      repo.sendError = StateError('offline');
      await controller().send('Hello');
      await pumpEventQueue();

      await controller().discard('cid-1');
      expect(shown(), [('Hello', SendStatus.queued)]);
    });
  });

  group('older messages', () {
    // A conversation longer than one page: seq 1 to 250, all from them.
    void longConversation() =>
        repo.history[other] = [for (var s = 1; s <= 250; s++) theirs(s, 'm$s', clientId: 'c$s')];

    test('a conversation shorter than a page has nothing older', () async {
      repo.history[other] = [theirs(1, 'Hello')];
      await start();

      expect(state().hasOlder, isFalse);
    });

    test('a full page may have more before it', () async {
      longConversation();
      await start();

      expect(state().messages, hasLength(ChatRepository.pageSize));
      expect(state().messages.first.seq, 51);
      expect(state().hasOlder, isTrue);
    });

    test('loads the page before the oldest message shown, in order, and then knows it reached the start', () async {
      longConversation();
      await start();

      await controller().loadOlder();

      expect(repo.olderRequests.last, 51);
      expect(state().messages.map((m) => m.seq), [for (var s = 1; s <= 250; s++) s]);
      expect(state().hasOlder, isFalse);
      expect(state().loadingOlder, isFalse);
    });

    test('older messages are not saved on the device, so the saved copy stays one page', () async {
      longConversation();
      await start();
      await controller().loadOlder();

      expect(await store.cachedMessages('me', other), hasLength(ChatRepository.pageSize));
    });

    test('a failed load keeps what is shown and can be tried again', () async {
      longConversation();
      await start();

      repo.fetchError = StateError('offline');
      await controller().loadOlder();
      expect(state().olderFailed, isTrue);
      expect(state().hasOlder, isTrue);
      expect(state().messages, hasLength(ChatRepository.pageSize));

      repo.fetchError = null;
      await controller().loadOlder();
      expect(state().olderFailed, isFalse);
      expect(state().messages, hasLength(250));
    });

    test('a second tap while loading asks the server once', () async {
      longConversation();
      await start();
      final before = repo.fetchMessagesCalls;

      await Future.wait([controller().loadOlder(), controller().loadOlder()]);

      expect(repo.fetchMessagesCalls, before + 1);
    });

    test('a reconnection after scrolling back does not offer the start again', () async {
      longConversation();
      await start();
      await controller().loadOlder();
      repo.subscribed(other);
      repo.subscribed(other); // dropped and came back: the latest page is fetched again
      await pumpEventQueue();

      expect(state().hasOlder, isFalse);
      expect(state().messages, hasLength(250));
    });
  });

  group('when the live connection comes back', () {
    test('the first connection does not fetch again; a reconnection does', () async {
      await start();
      final fetchesAtStart = repo.fetchMessagesCalls;

      repo.subscribed(other); // the connection is established for the first time
      await pumpEventQueue();
      expect(repo.fetchMessagesCalls, fetchesAtStart);

      repo.subscribed(other); // it dropped and came back
      await pumpEventQueue();
      expect(repo.fetchMessagesCalls, fetchesAtStart + 1);
    });

    test('messages sent while it was down are fetched, since the server does not replay them', () async {
      repo.history[other] = [theirs(1, 'Hello')];
      await start();
      repo.subscribed(other);

      repo.history[other] = [theirs(1, 'Hello'), theirs(2, 'You there?'), theirs(3, 'Hello??')]; // missed
      repo.subscribed(other);
      await pumpEventQueue();

      expect(shown().map((m) => m.$1), ['Hello', 'You there?', 'Hello??']);
      expect((await store.cachedMessages('me', other)).map((m) => m.seq), [1, 2, 3]);
    });

    test('and anything waiting to be sent is tried at once', () async {
      retryDelay = const Duration(hours: 1); // far too long to wait for
      await start();
      repo.subscribed(other);
      repo.sendError = StateError('offline');
      await controller().send('Hello');
      await pumpEventQueue();
      expect(shown(), [('Hello', SendStatus.queued)]);

      repo.sendError = null;
      repo.subscribed(other); // the connection is back
      await wait(40);

      expect(shown(), [('Hello', SendStatus.sent)]);
    });
  });

  group('signing out', () {
    Session session(String id) => Session(
      accessToken: 'token',
      tokenType: 'bearer',
      user: User(
        id: id,
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-11-10T00:00:00Z',
      ),
    );

    test('forgets what was kept on the device for that user, and nobody else\'s', () async {
      final sessions = StreamController<Session?>();
      addTearDown(sessions.close);
      final signedIn = ProviderContainer(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repo),
          chatStoreProvider.overrideWithValue(store),
          sessionProvider.overrideWith((ref) => sessions.stream),
        ],
      );
      addTearDown(signedIn.dispose);

      signedIn.listen(currentUserIdProvider, (_, _) {});
      sessions.add(session('me'));
      await pumpEventQueue();
      signedIn.read(chatOutboxProvider); // the outbox watches who is signed in

      await store.cacheMessages('me', other, [theirs(1, 'Private')]);
      await store.enqueue(
        'me',
        OutboxEntry(clientId: 'c', otherId: other, body: 'unsent', createdAt: DateTime.utc(2026)),
      );
      await store.cacheMessages('someone-else', other, [theirs(2, 'Not mine to touch')]);

      sessions.add(null); // signed out
      await pumpEventQueue();

      expect(await store.cachedMessages('me', other), isEmpty);
      expect(await store.outbox('me'), isEmpty);
      expect(await store.cachedMessages('someone-else', other), hasLength(1));
    });
  });
}

var _ids = 0;
