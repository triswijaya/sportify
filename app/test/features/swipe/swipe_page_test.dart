import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/chat_ui.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/chat/ui/conversation_page.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';
import 'package:sportify/features/swipe/data/candidate.dart';
import 'package:sportify/features/swipe/data/swipe_repository.dart';
import 'package:sportify/features/swipe/ui/swipe_page.dart';

import '../../support/candidates.dart';
import '../../support/fake_chat_repository.dart';
import '../../support/fake_profile_repository.dart';
import '../../support/fake_swipe_repository.dart';

void main() {
  late FakeSwipeRepository repo;

  /// A 402 x 874 phone screen, with the swipe page inside a Scaffold like in the app.
  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          swipeRepositoryProvider.overrideWithValue(repo),
          profileRepositoryProvider.overrideWithValue(FakeProfileRepository()),
          chatRepositoryProvider.overrideWithValue(FakeChatRepository()),
          chatStoreProvider.overrideWithValue(MemoryChatStore()),
          currentUserIdProvider.overrideWithValue('me'),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: SwipePage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    repo = FakeSwipeRepository(
      batches: [
        [candidate('c1', name: 'Ana', score: 92, bio: 'Loves doubles'), candidate('c2', name: 'Ben')],
      ],
    );
  });

  Finder card(String id) => find.byKey(Key('card-$id'));

  group('the card', () {
    testWidgets('shows who they are, what they play and how well they fit', (tester) async {
      await pumpPage(tester);

      // Look inside Ana's card: the card waiting underneath has the same sports.
      Finder onAna(String text) => find.descendant(of: card('c1'), matching: find.text(text));
      expect(onAna('Ana'), findsOneWidget);
      expect(onAna('@user_c1'), findsOneWidget);
      expect(onAna('Badminton · Casual'), findsOneWidget);
      expect(onAna('Running · Beginner'), findsOneWidget);
      expect(onAna('92% match'), findsOneWidget);
    });

    testWidgets('the next card waits underneath', (tester) async {
      await pumpPage(tester);
      expect(find.text('Ben'), findsOneWidget);
    });
  });

  group('buttons', () {
    testWidgets('Like swipes the top card right', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();

      expect(repo.swipeCalls.single, (id: 'c1', choice: SwipeChoice.like));
      expect(find.text('Ana'), findsNothing);
      expect(find.text('Ben'), findsOneWidget);
    });

    testWidgets('Nope swipes the top card left', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('nope')));
      await tester.pumpAndSettle();

      expect(repo.swipeCalls.single, (id: 'c1', choice: SwipeChoice.pass));
    });

    testWidgets('the buttons are off when there is nobody to swipe', (tester) async {
      repo.batches.clear();
      await pumpPage(tester);

      for (final key in ['like', 'nope', 'details']) {
        final button = find.descendant(of: find.byKey(Key(key)), matching: find.byType(IconButton));
        expect(tester.widget<IconButton>(button).onPressed, isNull, reason: key);
      }
    });
  });

  group('swiping several cards in a row', () {
    setUp(() {
      repo.batches
        ..clear()
        ..add([candidate('c1', name: 'Ana'), candidate('c2', name: 'Ben'), candidate('c3', name: 'Cy')]);
    });

    testWidgets('each swipe takes the card that is on top at that moment', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('nope')));
      await tester.pumpAndSettle();

      expect(repo.swipeCalls, [
        (id: 'c1', choice: SwipeChoice.like),
        (id: 'c2', choice: SwipeChoice.like),
        (id: 'c3', choice: SwipeChoice.pass),
      ]);
    });

    testWidgets('a card that moves up to the top settles exactly where the first one was', (tester) async {
      await pumpPage(tester);
      final topRect = tester.getRect(card('c1'));

      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();

      expect(tester.getRect(card('c2')), topRect);
    });

    testWidgets('a dragged card can be swiped again after the one before it left', (tester) async {
      await pumpPage(tester);
      await tester.drag(card('c1'), const Offset(300, 0));
      await tester.pumpAndSettle();
      await tester.drag(card('c2'), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(repo.swipeCalls.map((c) => c.id), ['c1', 'c2']);
    });

    testWidgets('after a refused swipe the same card is back on top, at rest and swipeable', (tester) async {
      await pumpPage(tester);
      final topRect = tester.getRect(card('c1'));

      repo.swipeError = StateError('offline');
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't save your swipe. Try again."), findsOneWidget);
      // c1 is back in the top position. It slid back on a spring, so allow for rounding.
      final back = tester.getRect(card('c1'));
      expect((back.topLeft - topRect.topLeft).distance, lessThan(0.5));
      expect((back.size.width - topRect.width).abs(), lessThan(0.5));

      repo.swipeError = null;
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();
      expect(repo.swipeCalls.map((c) => c.id), ['c1', 'c1']); // and it can be swiped again
    });
  });

  group('dragging the card', () {
    testWidgets('far enough to the right is a like', (tester) async {
      await pumpPage(tester);
      await tester.drag(card('c1'), const Offset(300, 0));
      await tester.pumpAndSettle();

      expect(repo.swipeCalls.single, (id: 'c1', choice: SwipeChoice.like));
      expect(find.text('Ana'), findsNothing);
    });

    testWidgets('far enough to the left is a pass', (tester) async {
      await pumpPage(tester);
      await tester.drag(card('c1'), const Offset(-300, 0));
      await tester.pumpAndSettle();

      expect(repo.swipeCalls.single, (id: 'c1', choice: SwipeChoice.pass));
    });

    testWidgets('a short drag springs back and swipes nothing', (tester) async {
      await pumpPage(tester);
      final before = tester.getTopLeft(card('c1'));

      await tester.drag(card('c1'), const Offset(40, 10));
      await tester.pumpAndSettle();

      expect(repo.swipeCalls, isEmpty);
      expect(find.text('Ana'), findsOneWidget);
      expect((tester.getTopLeft(card('c1')) - before).distance, lessThan(1));
    });

    testWidgets('a quick flick counts even over a short distance', (tester) async {
      await pumpPage(tester);
      await tester.fling(card('c1'), const Offset(90, 0), 2500);
      await tester.pumpAndSettle();

      expect(repo.swipeCalls.single, (id: 'c1', choice: SwipeChoice.like));
    });

    testWidgets('the card follows the finger while it is held', (tester) async {
      await pumpPage(tester);
      final before = tester.getCenter(card('c1'));

      final gesture = await tester.startGesture(before);
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();

      expect(tester.getCenter(card('c1')).dx, greaterThan(before.dx + 40));
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });

  group('the match screen', () {
    testWidgets('appears when a like turns into a match, and can be closed', (tester) async {
      repo.matches.add('c1');
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();

      expect(find.text("It's a match!"), findsOneWidget);
      expect(find.text('You and Ana liked each other.'), findsOneWidget);
      expect(find.text('Message Ana'), findsOneWidget);

      await tester.tap(find.text('Keep Swiping'));
      await tester.pumpAndSettle();
      expect(find.text("It's a match!"), findsNothing);
      expect(find.text('Ben'), findsOneWidget);
    });

    testWidgets('Message opens the conversation with the person you matched', (tester) async {
      repo.matches.add('c1');
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('message-match')));
      await tester.pumpAndSettle();

      expect(find.byType(ConversationPage), findsOneWidget);
      expect(find.descendant(of: find.byType(ChatHeader), matching: find.text('Ana')), findsOneWidget);
      expect(find.text("It's a match!"), findsNothing);
    });

    testWidgets('does not appear for a like that did not match', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();

      expect(find.text("It's a match!"), findsNothing);
    });
  });

  group('when the server refuses', () {
    testWidgets('the card comes back and the person is told', (tester) async {
      repo.swipeError = StateError('offline');
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('like')));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't save your swipe. Try again."), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
    });
  });

  group('empty and error states', () {
    testWidgets('says so when there is nobody left, and Refresh looks again', (tester) async {
      repo.batches.clear();
      await pumpPage(tester);

      expect(find.text("You've seen everyone for now."), findsOneWidget);

      repo.batches.add([candidate('n1', name: 'Newcomer')]);
      await tester.tap(find.byKey(const Key('refresh')));
      await tester.pumpAndSettle();

      expect(repo.fetchCalls, hasLength(2));
      expect(find.text('Newcomer'), findsOneWidget);
    });

    testWidgets('a failed load shows the reason and Try again recovers', (tester) async {
      repo.fetchError = StateError('offline');
      await pumpPage(tester);

      expect(find.text('Could not load people. Check your connection.'), findsOneWidget);

      repo
        ..fetchError = null
        ..batches
            .clear() // the failed load did not use up the first batch
        ..batches.add([candidate('n1', name: 'Newcomer')]);
      await tester.tap(find.byKey(const Key('retry')));
      await tester.pumpAndSettle();

      expect(find.text('Newcomer'), findsOneWidget);
    });
  });

  group('details', () {
    testWidgets('View profile opens the full profile of the top card', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byKey(const Key('details')));
      await tester.pumpAndSettle();

      // The bio is also on the card behind the sheet, so look inside the sheet only.
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text('Loves doubles')), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('Just For Fun')), findsOneWidget);
      expect(find.descendant(of: sheet, matching: find.text('Host Games')), findsOneWidget);
    });
  });

  group('filter', () {
    testWidgets('choosing a sport reloads the deck for it', (tester) async {
      repo.batches.add([candidate('t1', name: 'Tennis Tom')]);
      await pumpPage(tester);

      await tester.tap(find.byKey(const Key('filter')));
      await tester.pumpAndSettle();
      expect(find.text('All sports'), findsOneWidget);

      await tester.tap(find.text('Tennis'));
      await tester.pumpAndSettle();

      expect(repo.fetchCalls.last.sport, 'tennis');
      expect(find.text('Tennis Tom'), findsOneWidget);
    });

    testWidgets('"All sports" clears the filter', (tester) async {
      repo.batches.addAll([
        [candidate('t1')],
        [candidate('a1')],
      ]);
      await pumpPage(tester);

      await tester.tap(find.byKey(const Key('filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tennis'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('All sports'));
      await tester.pumpAndSettle();

      expect(repo.fetchCalls.last.sport, isNull);
    });
  });
}
