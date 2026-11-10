import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/state/chat_controller.dart';

import '../../support/fake_chat_repository.dart';

void main() {
  const other = 'them';
  late FakeChatRepository repo;
  late ProviderContainer container;

  Future<void> start({Map<String, List<dynamic>>? history}) async {
    container = ProviderContainer(overrides: [
      chatRepositoryProvider.overrideWithValue(repo),
      currentUserIdProvider.overrideWithValue('me'),
      // Predictable client ids: cid-1, cid-2, ...
      clientIdGeneratorProvider.overrideWithValue(() => 'cid-${++_ids}'),
    ]);
    addTearDown(container.dispose);
    container.listen(chatControllerProvider(other), (_, _) {}); // it auto-disposes; keep it alive
    await pumpEventQueue();
  }

  ChatController controller() => container.read(chatControllerProvider(other).notifier);
  ChatState state() => container.read(chatControllerProvider(other));
  List<(String, SendStatus)> shown() => state().messages.map((m) => (m.body, m.status)).toList();

  setUp(() {
    _ids = 0;
    repo = FakeChatRepository();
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
    });

    test('a failed load is reported and can be retried', () async {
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
    });
  });

  group('when sending fails', () {
    test('the message stays, marked as failed, and can be retried', () async {
      await start();
      repo.sendError = StateError('offline');
      await controller().send('Hello');

      expect(shown(), [('Hello', SendStatus.failed)]);
      expect(state().messages.single.retryable, isTrue);

      repo.sendError = null;
      await controller().retry('cid-1');
      expect(shown(), [('Hello', SendStatus.sent)]);
    });

    test('a retry uses the same client id, so it can never post twice', () async {
      await start();
      repo.sendError = StateError('offline');
      await controller().send('Hello');
      repo.sendError = null;
      await controller().retry('cid-1');

      expect(repo.sent.map((s) => s.clientId), ['cid-1', 'cid-1']);
      expect(state().messages, hasLength(1));
    });

    test('a send that actually reached the server but whose answer was lost is not doubled by the retry', () async {
      await start();
      // The server stored the message, but the connection dropped before the answer came back.
      repo.echoSends = true;
      repo.sendError = StateError('connection dropped');
      await controller().send('Hello');
      expect(shown(), [('Hello', SendStatus.failed)]);
      // (the fake stores nothing on error, so deliver what the server would have stored)
      repo.deliver(other, mine(1000, 'Hello', clientId: 'cid-1'));
      await pumpEventQueue();

      expect(shown(), [('Hello', SendStatus.sent)]); // the live copy confirms it; no second bubble
    });

    test('a refusal that a retry cannot fix is not retried', () async {
      await start();
      repo.sendError = const ChatFailure(ChatFailureKind.notMatched, 'You can only message someone you matched with.');
      await controller().send('Hello');

      final message = state().messages.single;
      expect(message.status, SendStatus.failed);
      expect(message.retryable, isFalse);
      expect(message.failure, 'You can only message someone you matched with.');

      await controller().retry('cid-1');
      expect(repo.sent, hasLength(1)); // not sent again
    });

    test('retrying one failed message leaves the others alone', () async {
      await start();
      repo.sendError = StateError('offline');
      await controller().send('one');
      await controller().send('two');
      repo.sendError = null;
      await controller().retry('cid-2');

      // What the server stored comes first; the unsent message waits below with its retry.
      // That is also where it will land: a retry gets a later seq than "two".
      expect(shown(), [('two', SendStatus.sent), ('one', SendStatus.failed)]);
    });
  });
}

var _ids = 0;
