import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_controller.dart' show clientIdGeneratorProvider;
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/open_play/data/game_chat_repository.dart';
import 'package:sportify/features/push/data/push_notifier.dart';
import 'package:sportify/features/open_play/state/game_chat_controller.dart';
import 'package:sportify/features/open_play/state/game_chat_providers.dart';

import '../../support/fake_game_chat_repository.dart';
import '../../support/fake_push.dart';

void main() {
  late FakeGameChatRepository repo;
  late FakePushNotifier push;
  late MemoryChatStore store;
  late ProviderContainer container;
  var ids = 0;

  /// Opens the chat. Calling it again with the same [store] is the app being closed and opened.
  Future<void> start() async {
    container = ProviderContainer(
      overrides: [
        gameChatRepositoryProvider.overrideWithValue(repo),
        chatStoreProvider.overrideWithValue(store),
        pushNotifierProvider.overrideWithValue(push),
        currentUserIdProvider.overrideWithValue('me'),
        clientIdGeneratorProvider.overrideWithValue(() => 'client-${++ids}'),
      ],
    );
    addTearDown(container.dispose);
    container.listen(gameChatControllerProvider('g1'), (_, _) {}); // it auto-disposes; keep it alive
    await pumpEventQueue();
  }

  GameChatController controller() => container.read(gameChatControllerProvider('g1').notifier);
  GameChatState state() => container.read(gameChatControllerProvider('g1'));
  /// Sends, and lets the outbox's answer reach the screen's state.
  Future<void> send(String text) async {
    await controller().send(text);
    await pumpEventQueue();
  }

  List<String> bodies() => state().messages.map((m) => m.body).toList();

  setUp(() {
    repo = FakeGameChatRepository();
    push = FakePushNotifier();
    store = MemoryChatStore();
    ids = 0;
  });

  group('loading', () {
    test('shows the history oldest first, with who wrote each message', () async {
      repo.history['g1'] = [theirs(1, 'hi all'), mine(2, 'hello'), theirs(3, 'see you', from: 'u2', name: 'Dimas')];
      await start();

      expect(bodies(), ['hi all', 'hello', 'see you']);
      expect(state().messages.map((m) => m.mine), [false, true, false]);
      expect(state().nameOf('u1'), 'Rani');
      expect(state().nameOf('u2'), 'Dimas');
      expect(state().loading, isFalse);
    });

    test('a failed load says so, and reload recovers', () async {
      repo.fetchError = StateError('offline');
      await start();
      expect(state().error, isNotNull);
      expect(state().messages, isEmpty);

      repo.fetchError = null;
      repo.history['g1'] = [theirs(1, 'hi all')];
      await controller().reload();
      expect(state().error, isNull);
      expect(bodies(), ['hi all']);
    });
  });

  group('saved messages', () {
    test('what was saved on the device shows at once, with names, before the server answers', () async {
      await store.cacheGameMessages('me', 'g1', [theirs(1, 'Saved earlier', name: 'Rani')]);
      repo.fetchHold = Completer<void>();
      await start();

      expect(bodies(), ['Saved earlier']);
      expect(state().nameOf('u1'), 'Rani');
      expect(state().loading, isFalse); // not a spinner: there is something to read

      repo.fetchHold!.complete();
      await pumpEventQueue();
    });

    test('what the server sends is saved for next time', () async {
      repo.history['g1'] = [theirs(1, 'hi all'), mine(2, 'hello')];
      await start();

      expect((await store.cachedGameMessages('me', 'g1')).map((m) => m.body), ['hi all', 'hello']);
    });

    test('a message that arrives live is saved too', () async {
      await start();
      repo.deliver('g1', theirs(1, 'Live one'));
      await pumpEventQueue();

      expect((await store.cachedGameMessages('me', 'g1')).single.body, 'Live one');
    });

    test('my own message is saved once the server has it', () async {
      await start();
      await send('on my way');

      expect((await store.cachedGameMessages('me', 'g1')).map((m) => m.body), ['on my way']);
    });

    test('offline: saved messages stay on screen and the person is told they are saved ones', () async {
      await store.cacheGameMessages('me', 'g1', [theirs(1, 'Saved earlier')]);
      repo.fetchError = StateError('offline');
      await start();

      expect(bodies(), ['Saved earlier']);
      expect(state().offline, isTrue);
      expect(state().error, isNull); // not an error screen
    });

    test('offline with nothing saved is still an error', () async {
      repo.fetchError = StateError('offline');
      await start();

      expect(state().offline, isFalse);
      expect(state().error, isNotNull);
    });

    test('back online, reloading clears the offline notice and brings what was missed', () async {
      await store.cacheGameMessages('me', 'g1', [theirs(1, 'Saved earlier')]);
      repo.fetchError = StateError('offline');
      await start();

      repo.fetchError = null;
      repo.history['g1'] = [theirs(1, 'Saved earlier'), theirs(2, 'New one')];
      await controller().reload();

      expect(state().offline, isFalse);
      expect(bodies(), ['Saved earlier', 'New one']);
    });

    test('opened again after the app was closed, the chat comes from the device', () async {
      repo.history['g1'] = [theirs(1, 'hi all'), theirs(2, 'see you', from: 'u2', name: 'Dimas')];
      await start();
      container.dispose(); // the app is closed

      repo.fetchError = StateError('no signal');
      await start(); // opened again with the same store

      expect(bodies(), ['hi all', 'see you']);
      expect(state().nameOf('u2'), 'Dimas');
      expect(state().offline, isTrue);
    });
  });

  group('older messages', () {
    // A chat longer than one page: seq 1 to 250, from two players.
    void longChat() => repo.history['g1'] = [
      for (var s = 1; s <= 250; s++) theirs(s, 'm$s', from: s.isEven ? 'u1' : 'u2', name: s.isEven ? 'Rani' : 'Dimas'),
    ];

    test('a chat shorter than a page has nothing older', () async {
      repo.history['g1'] = [theirs(1, 'Hello')];
      await start();

      expect(state().hasOlder, isFalse);
    });

    test('loads the page before the oldest message shown, with names, then knows it reached the start', () async {
      longChat();
      await start();
      expect(state().hasOlder, isTrue);
      expect(state().messages.first.seq, 51);

      await controller().loadOlder();

      expect(repo.olderRequests.last, 51);
      expect(state().messages.map((m) => m.seq), [for (var s = 1; s <= 250; s++) s]);
      expect(state().nameOf('u2'), 'Dimas');
      expect(state().hasOlder, isFalse);
    });

    test('a failed load keeps what is shown and can be tried again', () async {
      longChat();
      await start();

      repo.fetchError = StateError('offline');
      await controller().loadOlder();
      expect(state().olderFailed, isTrue);
      expect(state().messages, hasLength(GameChatRepository.pageSize));

      repo.fetchError = null;
      await controller().loadOlder();
      expect(state().olderFailed, isFalse);
      expect(state().messages, hasLength(250));
    });

    test('a second tap while loading asks the server once', () async {
      longChat();
      await start();
      final before = repo.fetchCalls;

      await Future.wait([controller().loadOlder(), controller().loadOlder()]);

      expect(repo.fetchCalls, before + 1);
    });

    test('a reconnection after scrolling back does not offer the start again', () async {
      longChat();
      await start();
      await controller().loadOlder();
      repo.subscribed('g1');
      repo.subscribed('g1');
      await pumpEventQueue();

      expect(state().hasOlder, isFalse);
      expect(state().messages, hasLength(250));
    });
  });

  group('live messages', () {
    test('a message from someone else appears, and an unknown sender name is looked up', () async {
      repo.names['u3'] = 'Sari';
      await start();

      repo.deliver('g1', theirs(5, 'I just joined', from: 'u3', name: null));
      await pumpEventQueue();

      expect(bodies(), ['I just joined']);
      expect(repo.nameCalls, ['u3']);
      expect(state().nameOf('u3'), 'Sari');
    });

    test('a name that is already known is not looked up again', () async {
      repo.history['g1'] = [theirs(1, 'hi', from: 'u1', name: 'Rani')];
      await start();

      repo.deliver('g1', theirs(2, 'again', from: 'u1', name: null));
      await pumpEventQueue();

      expect(repo.nameCalls, isEmpty);
    });

    test('the echo of my own send does not show twice', () async {
      repo.echoSends = true;
      await start();
      await send('hello team');
      await pumpEventQueue();

      expect(bodies(), ['hello team']);
    });

    test('a reconnection fetches what was missed, the first connection does not', () async {
      await start();
      final loads = repo.fetchCalls;

      repo.subscribed('g1'); // the first connection: history was loaded anyway
      await pumpEventQueue();
      expect(repo.fetchCalls, loads);

      repo.history['g1'] = [theirs(9, 'sent while you were away')];
      repo.subscribed('g1'); // it dropped and came back
      await pumpEventQueue();
      expect(bodies(), ['sent while you were away']);
    });
  });

  group('notifying the others', () {
    test('a stored message is announced for pushing, by its server id', () async {
      await start();
      await send('hello team');
      await pumpEventQueue();

      expect(push.calls, hasLength(1));
      expect(push.calls.single.kind, PushKind.gameMessage);
      expect(push.calls.single.messageId, state().messages.single.id);
    });

    test('a message waiting for the connection is not announced until the server has it', () async {
      await start();
      repo.sendError = const GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.');
      await send('hello team');
      await pumpEventQueue();
      expect(push.calls, isEmpty);

      repo.sendError = null;
      container.read(gameChatOutboxProvider).kick();
      await pumpEventQueue();
      expect(push.calls, hasLength(1));
    });
  });

  group('sending', () {
    test('shows the message at once as sending, then as sent', () async {
      await start();
      repo.hold = Completer<void>();
      final done = controller().send('  hello team  ');
      await pumpEventQueue();

      expect(state().messages.single.body, 'hello team');
      expect(state().messages.single.status, GameSendStatus.sending);
      expect(state().messages.single.mine, isTrue);

      repo.hold!.complete();
      await done;
      await pumpEventQueue();
      expect(state().messages.single.status, GameSendStatus.sent);
      expect(state().messages.single.seq, isNotNull);
    });

    test('a blank message sends nothing', () async {
      await start();
      await send('   ');
      expect(repo.sent, isEmpty);
      expect(state().messages, isEmpty);
    });

    test('a refusal is final: it says why and can only be discarded, also from the device', () async {
      await start();
      repo.sendError = const GameChatFailure(GameChatFailureKind.notInGame, "You're not in this game anymore.");
      await send('hello team');

      final failed = state().messages.single;
      expect(failed.status, GameSendStatus.failed);
      expect(failed.failure, "You're not in this game anymore.");

      container.read(gameChatOutboxProvider).kick(); // a refused message is not sent again
      await pumpEventQueue();
      expect(repo.sent, hasLength(1));

      await controller().discard(failed.clientId);
      expect(state().messages, isEmpty);
      expect(await store.outbox('me'), isEmpty);
    });
  });

  group('without a connection', () {
    const offline = GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.');

    test('the message waits, and goes out by itself when the connection is back', () async {
      await start();
      repo.sendError = offline;
      await send('hello team');

      expect(state().messages.single.status, GameSendStatus.queued);
      expect(await store.outbox('me', otherId: container.read(gameChatOutboxProvider).keyFor('g1')), hasLength(1));

      repo.sendError = null;
      container.read(gameChatOutboxProvider).kick();
      await pumpEventQueue();

      expect(state().messages.single.status, GameSendStatus.sent);
      expect(await store.outbox('me'), isEmpty);
      expect(repo.storedCount, 1);
    });

    test('an error that is not a refusal also just waits', () async {
      await start();
      repo.sendError = StateError('boom');
      await send('hello team');

      expect(state().messages.single.status, GameSendStatus.queued);
    });

    test('several messages go out in the order they were written', () async {
      await start();
      repo.sendError = offline;
      await send('first');
      await send('second');
      await send('third');

      repo.sendError = null;
      container.read(gameChatOutboxProvider).kick();
      await pumpEventQueue();

      final bodiesSent = repo.sent.map((s) => s.body).toList();
      expect(bodiesSent.sublist(bodiesSent.length - 3), ['first', 'second', 'third']);
      expect(bodies(), ['first', 'second', 'third']);
    });

    test('a message the server took but whose answer was lost is stored once', () async {
      await start();
      repo.dropAnswer = true;
      repo.sendError = offline;
      await send('hello team');
      expect(state().messages.single.status, GameSendStatus.queued);

      repo.dropAnswer = false;
      repo.sendError = null;
      container.read(gameChatOutboxProvider).kick();
      await pumpEventQueue();

      expect(repo.storedCount, 1);
      expect(state().messages, hasLength(1));
      expect(state().messages.single.status, GameSendStatus.sent);
    });

    test('closing the app does not lose it: opened again, it is still waiting and then goes out', () async {
      await start();
      repo.sendError = offline;
      await send('hello team');
      container.dispose(); // the app is closed

      repo.sendError = null;
      await start(); // opened again, on the same device
      expect(state().messages.single.body, 'hello team');
      expect(state().messages.single.status, GameSendStatus.queued);

      container.read(gameChatOutboxProvider).kick();
      await pumpEventQueue();
      expect(state().messages.single.status, GameSendStatus.sent);
      expect(repo.storedCount, 1);
      expect(await store.outbox('me'), isEmpty);
    });

    test('what waits belongs to its own game', () async {
      await start();
      repo.sendError = offline;
      await send('for g1');

      container.listen(gameChatControllerProvider('g2'), (_, _) {}); // another game's chat, same device
      await pumpEventQueue();
      expect(container.read(gameChatControllerProvider('g2')).messages, isEmpty);
    });

    test('a reconnection tries what is waiting', () async {
      await start();
      repo.subscribed('g1'); // the first connection
      repo.sendError = offline;
      await send('hello team');

      repo.sendError = null;
      repo.subscribed('g1'); // it dropped and came back
      await pumpEventQueue();

      expect(state().messages.single.status, GameSendStatus.sent);
    });
  });
}
