import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_models.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/chat/ui/chat_tab.dart';

import '../../support/fake_chat_repository.dart';

void main() {
  late FakeChatRepository repo;
  late MemoryChatStore store;

  Conversation convo(String id, String name, {String? last, String? lastSender}) => Conversation(
    otherId: id,
    username: 'user_$id',
    displayName: name,
    matchedAt: DateTime.utc(2026, 11, 9),
    lastBody: last,
    lastAt: last == null ? null : DateTime.utc(2026, 11, 10, 9),
    lastSenderId: lastSender,
  );

  Future<void> pumpTab(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repo),
          chatStoreProvider.overrideWithValue(store),
          currentUserIdProvider.overrideWithValue('me'),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: ChatTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    repo = FakeChatRepository();
    store = MemoryChatStore();
  });

  testWidgets('without a connection it shows the list as last seen', (tester) async {
    await store.cacheConversations('me', [convo('a', 'Rani', last: 'See you Saturday', lastSender: 'a')]);
    repo.conversationsError = StateError('offline');
    await pumpTab(tester);

    expect(find.text('Rani'), findsOneWidget);
    expect(find.text('See you Saturday'), findsOneWidget);
  });

  testWidgets('lists every match with a preview of the latest message', (tester) async {
    repo.conversations = [
      convo('a', 'Rani', last: 'See you Saturday', lastSender: 'a'),
      convo('b', 'Bayu', last: 'Sounds good', lastSender: 'me'),
      convo('c', 'Lina'),
    ];
    await pumpTab(tester);

    expect(find.text('Rani'), findsOneWidget);
    expect(find.text('See you Saturday'), findsOneWidget);
    expect(find.text('You: Sounds good'), findsOneWidget); // my own last message is marked
    // Nobody has written to Lina yet, so she is a new match to say hi to, not a conversation.
    expect(find.byKey(const Key('match-c')), findsOneWidget);
    expect(find.byKey(const Key('conversation-c')), findsNothing);
    expect(find.text('NEW MATCHES'), findsOneWidget);
    expect(find.text('RECENT CHATS'), findsOneWidget);
  });

  testWidgets('the search narrows the list by name or username', (tester) async {
    repo.conversations = [
      convo('a', 'Rani', last: 'Hi', lastSender: 'a'),
      convo('b', 'Bayu', last: 'Yo', lastSender: 'b'),
    ];
    await pumpTab(tester);

    await tester.enterText(find.byKey(const Key('chats-search')), 'ban');
    await tester.pump();
    expect(find.byKey(const Key('conversation-a')), findsNothing);
    expect(find.byKey(const Key('conversation-b')), findsNothing);
    expect(find.text('No conversations match.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('chats-search')), 'bay');
    await tester.pump();
    expect(find.byKey(const Key('conversation-b')), findsOneWidget);
    expect(find.byKey(const Key('conversation-a')), findsNothing);

    await tester.enterText(find.byKey(const Key('chats-search')), 'user_a');
    await tester.pump();
    expect(find.byKey(const Key('conversation-a')), findsOneWidget);
  });

  testWidgets('the bell says there is nothing yet', (tester) async {
    await pumpTab(tester);
    await tester.tap(find.byKey(const Key('chats-bell')));
    await tester.pump();
    expect(find.text('Belum ada notifikasi.'), findsOneWidget);
  });

  group('chatTime', () {
    final now = DateTime(2026, 11, 13, 15, 0);

    test('is the time for today', () {
      expect(chatTime(DateTime(2026, 11, 13, 9, 5), now), '09:05');
    });

    test('is the day and month for any other day', () {
      expect(chatTime(DateTime(2026, 6, 11, 9, 5), now), '11 Jun');
      expect(chatTime(DateTime(2026, 11, 12, 23, 59), now), '12 Nov');
    });
  });

  testWidgets('says so when there are no matches yet', (tester) async {
    await pumpTab(tester);
    expect(find.text('No matches yet. Keep swiping!'), findsOneWidget);
  });

  testWidgets('a failed load shows the reason and Try again recovers', (tester) async {
    repo.conversationsError = StateError('offline');
    await pumpTab(tester);
    expect(find.text('Could not load your chats.'), findsOneWidget);

    repo
      ..conversationsError = null
      ..conversations = [convo('a', 'Rani')];
    await tester.tap(find.byKey(const Key('chats-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Rani'), findsOneWidget);
  });

  testWidgets('tapping a match opens the conversation, and coming back refreshes the list', (tester) async {
    repo.conversations = [convo('a', 'Rani', last: 'Hi', lastSender: 'a')];
    await pumpTab(tester);
    expect(repo.fetchConversationsCalls, 1);

    await tester.tap(find.byKey(const Key('conversation-a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('message-input')), findsOneWidget);

    Navigator.of(tester.element(find.byKey(const Key('message-input')))).pop();
    await tester.pumpAndSettle();
    expect(repo.fetchConversationsCalls, 2); // the preview may have changed while chatting
  });
}
