import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/chat/data/chat_outbox.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/open_play/data/game_message.dart';

import '../../support/fake_chat_repository.dart';
import '../../support/fake_game_chat_repository.dart';

/// One-to-one chat and game chat share the on-device store. Each outbox must send only its own
/// messages: a game message sent as a direct message (or the other way round) would be refused and
/// then marked as failed for good.
void main() {
  final at = DateTime.utc(2026, 11, 11, 9);

  test('each outbox sends only the messages of its own kind', () async {
    final store = MemoryChatStore();
    final chats = FakeChatRepository();
    final games = FakeGameChatRepository();
    final direct = ChatOutbox(repo: chats, store: store, ownerId: () => 'me');
    final group = Outbox<GameMessage>(send: games.send, store: store, ownerId: () => 'me', prefix: gameOutboxPrefix);
    addTearDown(() {
      direct.dispose();
      group.dispose();
    });

    // Both were written while offline, so both are waiting in the same store.
    await store.enqueue('me', OutboxEntry(clientId: 'd1', otherId: 'user-7', body: 'hi there', createdAt: at));
    await store.enqueue(
      'me',
      OutboxEntry(clientId: 'g1', otherId: group.keyFor('game-9'), body: 'hi team', createdAt: at),
    );

    await direct.flush();
    await group.flush();

    expect(chats.sent.map((s) => (s.to, s.body)), [('user-7', 'hi there')]);
    expect(games.sent.map((s) => (s.gameId, s.body)), [('game-9', 'hi team')]);
    expect(await store.outbox('me'), isEmpty); // both were delivered, none marked failed
  });

  test('a message waiting for a game is found by the game, not by a person with the same id', () async {
    final store = MemoryChatStore();
    final group = Outbox<GameMessage>(
      send: FakeGameChatRepository().send,
      store: store,
      ownerId: () => 'me',
      prefix: gameOutboxPrefix,
    );
    addTearDown(group.dispose);

    await group.send('same-id', 'hello', 'c1', at);
    expect(await store.outbox('me', otherId: group.keyFor('same-id')), isEmpty); // already sent
    expect(group.keyFor('same-id'), isNot('same-id'));
  });
}
