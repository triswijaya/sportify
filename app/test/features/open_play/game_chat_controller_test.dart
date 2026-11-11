import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/state/chat_controller.dart' show clientIdGeneratorProvider;
import 'package:sportify/features/open_play/data/game_chat_repository.dart';
import 'package:sportify/features/push/data/push_notifier.dart';
import 'package:sportify/features/open_play/state/game_chat_controller.dart';

import '../../support/fake_game_chat_repository.dart';
import '../../support/fake_push.dart';

void main() {
  late FakeGameChatRepository repo;
  late FakePushNotifier push;
  late ProviderContainer container;
  var ids = 0;

  Future<void> start() async {
    container = ProviderContainer(
      overrides: [
        gameChatRepositoryProvider.overrideWithValue(repo),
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
  List<String> bodies() => state().messages.map((m) => m.body).toList();

  setUp(() {
    repo = FakeGameChatRepository();
    push = FakePushNotifier();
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
      await controller().send('hello team');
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
      await controller().send('hello team');
      await pumpEventQueue();

      expect(push.calls, hasLength(1));
      expect(push.calls.single.kind, PushKind.gameMessage);
      expect(push.calls.single.messageId, state().messages.single.id);
    });

    test('a message that did not reach the server is not announced', () async {
      await start();
      repo.sendError = const GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.');
      await controller().send('hello team');
      await pumpEventQueue();

      expect(push.calls, isEmpty);
    });

    test('a retry that gets through is announced once', () async {
      await start();
      repo.sendError = const GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.');
      await controller().send('hello team');
      repo.sendError = null;
      await controller().retry(state().messages.single.clientId);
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
      expect(state().messages.single.status, GameSendStatus.sent);
      expect(state().messages.single.seq, isNotNull);
    });

    test('a blank message sends nothing', () async {
      await start();
      await controller().send('   ');
      expect(repo.sent, isEmpty);
      expect(state().messages, isEmpty);
    });

    test('a dropped connection marks it failed but retryable, and Retry sends the same client id', () async {
      await start();
      repo.sendError = const GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.');
      await controller().send('hello team');

      final failed = state().messages.single;
      expect(failed.status, GameSendStatus.failed);
      expect(failed.retryable, isTrue);

      repo.sendError = null;
      await controller().retry(failed.clientId);

      expect(repo.sent.map((s) => s.clientId).toSet(), hasLength(1));
      expect(state().messages.single.status, GameSendStatus.sent);
      expect(repo.storedCount, 1);
    });

    test('a retry after the server took the message but the answer was lost stores one message', () async {
      await start();
      repo.dropAnswer = true;
      repo.sendError = const GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.');
      await controller().send('hello team');
      expect(state().messages.single.status, GameSendStatus.failed);

      repo.dropAnswer = false;
      repo.sendError = null;
      await controller().retry(state().messages.single.clientId);

      expect(repo.storedCount, 1);
      expect(state().messages, hasLength(1));
      expect(state().messages.single.status, GameSendStatus.sent);
    });

    test('a refusal is not retryable and can only be discarded', () async {
      await start();
      repo.sendError = const GameChatFailure(GameChatFailureKind.notInGame, "You're not in this game anymore.");
      await controller().send('hello team');

      final failed = state().messages.single;
      expect(failed.status, GameSendStatus.failed);
      expect(failed.retryable, isFalse);
      expect(failed.failure, "You're not in this game anymore.");

      await controller().retry(failed.clientId); // nothing happens for a refused message
      expect(repo.sent, hasLength(1));

      controller().discard(failed.clientId);
      expect(state().messages, isEmpty);
    });

    test('an unexpected error is treated like a dropped connection', () async {
      await start();
      repo.sendError = StateError('boom');
      await controller().send('hello team');

      expect(state().messages.single.status, GameSendStatus.failed);
      expect(state().messages.single.retryable, isTrue);
    });
  });
}
