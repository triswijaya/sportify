import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/chat_ui.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_controller.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/chat/ui/conversation_page.dart';

import '../../support/fake_chat_repository.dart';

void main() {
  late FakeChatRepository repo;
  late MemoryChatStore store;
  var ids = 0;

  /// A 402 x 874 phone screen with the conversation open.
  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(repo),
          chatStoreProvider.overrideWithValue(store),
          currentUserIdProvider.overrideWithValue('me'),
          clientIdGeneratorProvider.overrideWithValue(() => 'cid-${++ids}'),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const ConversationPage(otherId: 'them', name: 'Rani'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    ids = 0;
    repo = FakeChatRepository();
    store = MemoryChatStore();
  });

  Finder bubble(String clientId) => find.byKey(Key('msg-$clientId'));
  final input = find.byKey(const Key('message-input'));
  final send = find.byKey(const Key('send'));

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(input, text);
    await tester.pump();
  }

  group('earlier messages', () {
    final loadOlder = find.byKey(const Key('load-older'));

    Future<void> scrollToTop(WidgetTester tester) async {
      await tester.dragUntilVisible(loadOlder, find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
    }

    testWidgets('a short conversation has no button', (tester) async {
      repo.history['them'] = [theirs(1, 'Hello', clientId: 'c1')];
      await pumpPage(tester);

      expect(loadOlder, findsNothing);
    });

    testWidgets('a long one shows the button at the top, and tapping it loads the earlier page', (tester) async {
      repo.history['them'] = [for (var s = 1; s <= 210; s++) theirs(s, 'm$s', clientId: 'c$s')];
      await pumpPage(tester);
      expect(bubble('c5'), findsNothing);

      await scrollToTop(tester);
      await tester.tap(loadOlder);
      await tester.pumpAndSettle();

      expect(loadOlder, findsNothing); // nothing older is left
      await tester.dragUntilVisible(bubble('c1'), find.byType(ListView), const Offset(0, 600));
      expect(bubble('c1'), findsOneWidget);
    });

    testWidgets('a failed load says so on the button', (tester) async {
      repo.history['them'] = [for (var s = 1; s <= 210; s++) theirs(s, 'm$s', clientId: 'c$s')];
      await pumpPage(tester);
      repo.fetchError = StateError('offline');

      await scrollToTop(tester);
      await tester.tap(loadOlder);
      await tester.pumpAndSettle();

      expect(find.text('Could not load. Try again'), findsOneWidget);
    });
  });

  group('the conversation', () {
    testWidgets('is titled with the other person\'s name', (tester) async {
      await pumpPage(tester);
      expect(find.descendant(of: find.byType(ChatHeader), matching: find.text('Rani')), findsOneWidget);
    });

    testWidgets('shows the history, mine on the right and theirs on the left', (tester) async {
      repo.history['them'] = [theirs(1, 'Hello', clientId: 't1'), mine(2, 'Hi Rani', clientId: 'm1')];
      await pumpPage(tester);

      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Hi Rani'), findsOneWidget);
      expect(tester.getCenter(bubble('m1')).dx, greaterThan(tester.getCenter(bubble('t1')).dx));
    });

    testWidgets('invites the first message when there is none yet', (tester) async {
      await pumpPage(tester);
      expect(find.text('Say hi to Rani'), findsOneWidget);
    });

    testWidgets('a message that arrives live appears without reloading', (tester) async {
      await pumpPage(tester);
      repo.deliver('them', theirs(1, 'Are you free Saturday?'));
      await tester.pumpAndSettle();

      expect(find.text('Are you free Saturday?'), findsOneWidget);
      expect(find.text('Say hi to Rani'), findsNothing);
    });

    testWidgets('a failed load shows the reason and Try again recovers', (tester) async {
      repo.fetchError = StateError('offline');
      await pumpPage(tester);
      expect(find.text('Could not load the conversation.'), findsOneWidget);

      repo
        ..fetchError = null
        ..history['them'] = [theirs(1, 'Hello')];
      await tester.tap(find.byKey(const Key('conversation-retry')));
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
    });
  });

  group('writing', () {
    testWidgets('Send is off until there is something to send', (tester) async {
      await pumpPage(tester);
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await type(tester, '   ');
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await type(tester, 'Hello');
      expect(tester.widget<IconButton>(send).onPressed, isNotNull);
    });

    testWidgets('the message shows at once, the field clears, and the request goes out', (tester) async {
      repo.hold = Completer<void>();
      await pumpPage(tester);
      await type(tester, 'Hello Rani');
      await tester.tap(send);
      await tester.pump();

      expect(find.text('Hello Rani'), findsOneWidget); // on screen while the request is still open
      expect(find.byKey(const Key('sending-cid-1')), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      expect(repo.sent.single, (to: 'them', body: 'Hello Rani', clientId: 'cid-1'));

      repo.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sending-cid-1')), findsNothing);
    });

    testWidgets('the keyboard\'s send key sends too', (tester) async {
      await pumpPage(tester);
      await tester.enterText(input, 'From the keyboard');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pumpAndSettle();

      expect(repo.sent.single.body, 'From the keyboard');
    });
  });

  group('when a message is not sent', () {
    testWidgets('it stays, says it is waiting, and goes out by itself when the connection is back', (tester) async {
      repo.sendError = StateError('offline');
      await pumpPage(tester);
      await type(tester, 'Hello');
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(find.text('Hello'), findsOneWidget);
      expect(find.byKey(const Key('queued-cid-1')), findsOneWidget);
      expect(find.text('Waiting for connection'), findsOneWidget);

      repo.sendError = null;
      await tester.pump(const Duration(seconds: 3)); // the outbox tries again by itself
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('queued-cid-1')), findsNothing);
      expect(find.text('Hello'), findsOneWidget); // still one bubble
      expect(repo.sent.map((s) => s.clientId).toSet(), {'cid-1'}); // the same message each time
      expect(repo.storedCount, 1);
    });

    testWidgets('a refusal that cannot be fixed says why and can be discarded', (tester) async {
      repo.sendError = const ChatFailure(ChatFailureKind.notMatched, 'You can only message someone you matched with.');
      await pumpPage(tester);
      await type(tester, 'Hello');
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(find.text('You can only message someone you matched with.'), findsOneWidget);
      expect(find.byKey(const Key('queued-cid-1')), findsNothing);

      await tester.tap(find.byKey(const Key('discard-cid-1')));
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsNothing);
      expect(find.text('Say hi to Rani'), findsOneWidget);
    });
  });

  group('without a connection', () {
    testWidgets('the saved messages are shown with an offline notice, and Retry brings the rest', (tester) async {
      await store.cacheMessages('me', 'them', [theirs(1, 'Saved earlier', clientId: 't1')]);
      repo.fetchError = StateError('offline');
      await pumpPage(tester);

      expect(find.text('Saved earlier'), findsOneWidget);
      expect(find.byKey(const Key('offline-banner')), findsOneWidget);

      repo
        ..fetchError = null
        ..history['them'] = [theirs(1, 'Saved earlier', clientId: 't1'), theirs(2, 'Newer', clientId: 't2')];
      await tester.tap(find.byKey(const Key('offline-retry')));
      await tester.pumpAndSettle();

      expect(find.text('Newer'), findsOneWidget);
      expect(find.byKey(const Key('offline-banner')), findsNothing);
    });

    testWidgets('a message written earlier and never sent is still shown, waiting', (tester) async {
      repo.fetchError = StateError('offline');
      repo.sendError = StateError('offline');
      await store.enqueue(
        'me',
        OutboxEntry(
          clientId: 'old-1',
          otherId: 'them',
          body: 'Written on the train',
          createdAt: DateTime.utc(2026, 11, 10, 7),
        ),
      );
      await pumpPage(tester);

      expect(find.text('Written on the train'), findsOneWidget);
      expect(find.byKey(const Key('queued-old-1')), findsOneWidget);
    });
  });
}
