import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_controller.dart' show clientIdGeneratorProvider;
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/open_play/data/game_chat_repository.dart';
import 'package:sportify/features/open_play/state/game_chat_providers.dart';
import 'package:sportify/features/open_play/ui/game_chat_page.dart';

import '../../support/fake_game_chat_repository.dart';

void main() {
  late FakeGameChatRepository repo;
  var ids = 0;

  final store = MemoryChatStore();

  Future<void> openChat(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gameChatRepositoryProvider.overrideWithValue(repo),
          chatStoreProvider.overrideWithValue(store),
          currentUserIdProvider.overrideWithValue('me'),
          clientIdGeneratorProvider.overrideWithValue(() => 'client-${++ids}'),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const GameChatPage(gameId: 'g1', title: 'Evening doubles'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('game-message-input')), text);
    await tester.pump();
  }

  Future<void> sendTyped(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('game-send')));
    await tester.pumpAndSettle();
  }

  setUp(() {
    store.clearOwner('me');
    repo = FakeGameChatRepository();
    ids = 0;
  });

  testWidgets('shows the game, the messages, and who wrote the ones that are not mine', (tester) async {
    repo.history['g1'] = [theirs(1, 'hi all', from: 'u1', name: 'Rani'), mine(2, 'hello')];
    await openChat(tester);

    expect(find.text('Evening doubles'), findsOneWidget);
    expect(find.text('hi all'), findsOneWidget);
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Rani'), findsOneWidget); // above their message
    expect(find.text('Me'), findsNothing); // mine need no name
  });

  testWidgets('a long chat shows a button at the top that loads the earlier messages', (tester) async {
    repo.history['g1'] = [for (var s = 1; s <= 210; s++) theirs(s, 'm$s')];
    await openChat(tester);
    final loadOlder = find.byKey(const Key('load-older'));
    expect(find.text('m5'), findsNothing);

    await tester.dragUntilVisible(loadOlder, find.byType(ListView), const Offset(0, 600));
    await tester.tap(loadOlder);
    await tester.pumpAndSettle();

    expect(loadOlder, findsNothing);
    await tester.dragUntilVisible(find.text('m1'), find.byType(ListView), const Offset(0, 600));
    expect(find.text('m1'), findsOneWidget);
  });

  testWidgets('offline, the saved chat is shown with a notice, and Retry brings the latest', (tester) async {
    await store.cacheGameMessages('me', 'g1', [theirs(1, 'saved message')]);
    repo.fetchError = StateError('offline');
    await openChat(tester);

    expect(find.text('saved message'), findsOneWidget);
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);

    repo.fetchError = null;
    repo.history['g1'] = [theirs(1, 'saved message'), theirs(2, 'newer message')];
    await tester.tap(find.byKey(const Key('offline-retry')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('offline-banner')), findsNothing);
    expect(find.text('newer message'), findsOneWidget);
  });

  testWidgets('says so when nobody has written yet', (tester) async {
    await openChat(tester);
    expect(find.text('Say hi to the team'), findsOneWidget);
  });

  testWidgets('a message written in the box is sent, shown, and the box is cleared', (tester) async {
    await openChat(tester);
    await type(tester, 'hello team');
    await sendTyped(tester);

    expect(repo.sent.single.body, 'hello team');
    expect(repo.sent.single.gameId, 'g1');
    expect(find.text('hello team'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('game-message-input'))).controller!.text, isEmpty);
  });

  testWidgets('the send button is off until there is something to send', (tester) async {
    await openChat(tester);
    expect(tester.widget<IconButton>(find.byKey(const Key('game-send'))).onPressed, isNull);

    await type(tester, '   ');
    expect(tester.widget<IconButton>(find.byKey(const Key('game-send'))).onPressed, isNull);

    await type(tester, 'hi');
    expect(tester.widget<IconButton>(find.byKey(const Key('game-send'))).onPressed, isNotNull);
  });

  testWidgets('a message that could not be sent says it is waiting, and goes out by itself later', (tester) async {
    repo.sendError = const GameChatFailure(GameChatFailureKind.unknown, 'Not sent. Check your connection.');
    await openChat(tester);
    await type(tester, 'hello team');
    await sendTyped(tester);

    expect(find.text('hello team'), findsOneWidget);
    expect(find.text('Waiting for connection'), findsOneWidget);
    expect(find.text('Retry'), findsNothing); // nothing for the person to do

    repo.sendError = null;
    final container = ProviderScope.containerOf(tester.element(find.byType(GameChatPage)));
    container.read(gameChatOutboxProvider).kick();
    await tester.pumpAndSettle();

    expect(find.text('Waiting for connection'), findsNothing);
    expect(repo.storedCount, 1);
  });

  testWidgets('a refused message offers only Discard', (tester) async {
    repo.sendError = const GameChatFailure(GameChatFailureKind.notInGame, "You're not in this game anymore.");
    await openChat(tester);
    await type(tester, 'hello team');
    await sendTyped(tester);

    expect(find.text("You're not in this game anymore."), findsOneWidget);
    expect(find.text('Retry'), findsNothing);

    await tester.tap(find.byKey(const Key('game-discard-client-1')));
    await tester.pumpAndSettle();
    expect(find.text('hello team'), findsNothing);
  });

  testWidgets('a chat that cannot be loaded says so and Try again recovers', (tester) async {
    repo.fetchError = StateError('offline');
    await openChat(tester);
    expect(find.text('Could not load the chat.'), findsOneWidget);

    repo.fetchError = null;
    repo.history['g1'] = [theirs(1, 'hi all')];
    await tester.tap(find.byKey(const Key('game-chat-retry')));
    await tester.pumpAndSettle();
    expect(find.text('hi all'), findsOneWidget);
  });

  testWidgets('a message that arrives while the chat is open shows up', (tester) async {
    await openChat(tester);
    repo.deliver('g1', theirs(7, 'on my way', from: 'u1', name: 'Rani'));
    await tester.pumpAndSettle();

    expect(find.text('on my way'), findsOneWidget);
    expect(find.text('Rani'), findsOneWidget);
  });
}
