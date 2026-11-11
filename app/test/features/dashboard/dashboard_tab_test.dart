import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_models.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_controller.dart' show conversationsProvider;
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/chat/ui/conversation_page.dart';
import 'package:sportify/features/dashboard/state/dashboard_providers.dart';
import 'package:sportify/features/dashboard/ui/dashboard_tab.dart';
import 'package:sportify/features/dashboard/ui/skeleton.dart';
import 'package:sportify/features/home/state/home_tab.dart';
import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/open_play_detail_page.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';

import '../../support/fake_chat_repository.dart';
import '../../support/fake_open_play_repository.dart';

void main() {
  final now = DateTime(2026, 11, 11, 10, 0);
  DateTime after(Duration d) => now.add(d).toUtc();

  late FakeOpenPlayRepository games;
  late FakeChatRepository chats;
  List<SportPick> mySports = const [SportPick('badminton', SkillLevel.advanced)];
  List<Conversation> matches = [];
  Object? conversationsError;

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    double width = 390,
    double height = 844,
    double text = 1,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        openPlayRepositoryProvider.overrideWithValue(games),
        chatRepositoryProvider.overrideWithValue(chats),
        chatStoreProvider.overrideWithValue(MemoryChatStore()),
        currentUserIdProvider.overrideWithValue('me'),
        nowProvider.overrideWith((ref) => Stream.value(now)),
        mySportsProvider.overrideWith((ref) async => mySports),
        myProfileProvider.overrideWith(
          (ref) async => const Profile(id: 'me', username: 'ana', displayName: 'Ana Android'),
        ),
        conversationsProvider.overrideWith((ref) async {
          if (conversationsError != null) throw conversationsError!;
          return matches;
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MediaQuery(
          data: MediaQueryData(size: Size(width, height), textScaler: TextScaler.linear(text)),
          child: MaterialApp(
            theme: buildTheme(),
            home: const Scaffold(body: DashboardTab()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Conversation match(String id, String name) =>
      Conversation(otherId: id, username: 'u_$id', displayName: name, matchedAt: now.toUtc());

  setUp(() {
    games = FakeOpenPlayRepository(
      games: [
        game('mine', title: 'Evening doubles', joined: true, startsAt: after(const Duration(hours: 3))),
        game('bad', title: 'Sunday smash', startsAt: after(const Duration(days: 2))),
        game(
          'run',
          title: 'Easy run',
          sportSlug: 'running',
          sportName: 'Running',
          startsAt: after(const Duration(days: 1)),
        ),
        game('full', title: 'Packed court', players: 4, maxPlayers: 4, startsAt: after(const Duration(days: 1))),
      ],
    );
    chats = FakeChatRepository();
    mySports = const [SportPick('badminton', SkillLevel.advanced)];
    matches = [match('u1', 'Rani'), match('u2', 'Dimas')];
    conversationsError = null;
  });

  testWidgets('greets me by my first name, with a line for the time of day', (tester) async {
    await pump(tester);

    expect(find.text('Hi, Ana 👋'), findsOneWidget);
    expect(find.text('Ready to move this morning?'), findsOneWidget);
  });

  group('quick actions', () {
    testWidgets('Find a game goes to Open Play, Find a partner to Swipe, the chat button to Chat', (tester) async {
      final container = await pump(tester);

      await tester.tap(find.byKey(const Key('dash-find-game')));
      expect(container.read(homeTabProvider), AppTab.openPlay);

      await tester.tap(find.byKey(const Key('dash-find-partner')));
      expect(container.read(homeTabProvider), AppTab.swipe);

      await tester.tap(find.byKey(const Key('dash-chat')));
      expect(container.read(homeTabProvider), AppTab.chat);
    });
  });

  group('up next', () {
    testWidgets('shows the soonest game I am in, and when it starts', (tester) async {
      await pump(tester);

      expect(find.byKey(const Key('dash-next-game')), findsOneWidget);
      expect(find.text('Evening doubles'), findsWidgets);
      expect(find.text('in 3 h'), findsOneWidget);
    });

    testWidgets('opens the game', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('dash-next-game')));
      await tester.pumpAndSettle();

      expect(find.byType(OpenPlayDetailPage), findsOneWidget);
    });

    testWidgets('without one, invites me to find a game', (tester) async {
      games.games = [game('bad', title: 'Sunday smash', startsAt: after(const Duration(days: 2)))];
      final container = await pump(tester);

      expect(find.byKey(const Key('dash-next-game')), findsNothing);
      expect(find.text('No games coming up yet'), findsOneWidget);

      await tester.tap(find.byKey(const Key('dash-next-empty-action')));
      expect(container.read(homeTabProvider), AppTab.openPlay);
    });
  });

  group('recommended', () {
    testWidgets('lists games I can join, my sports first, and none I am in or that are full', (tester) async {
      await pump(tester);

      expect(find.byKey(const Key('rec-bad')), findsOneWidget);
      expect(find.byKey(const Key('rec-run')), findsOneWidget);
      expect(find.byKey(const Key('rec-mine')), findsNothing);
      expect(find.byKey(const Key('rec-full')), findsNothing);

      // badminton (my sport) is before running even though running starts earlier
      final bad = tester.getTopLeft(find.byKey(const Key('rec-bad'))).dx;
      final run = tester.getTopLeft(find.byKey(const Key('rec-run'))).dx;
      expect(bad, lessThan(run));
    });

    testWidgets('joining from here puts the game in Up next and takes it off the list', (tester) async {
      games.games = [game('bad', title: 'Sunday smash', startsAt: after(const Duration(hours: 1)))];
      await pump(tester);

      await tester.tap(find.byKey(const Key('rec-join-bad')));
      await tester.pumpAndSettle();

      expect(games.joinCalls, ['bad']);
      expect(find.byKey(const Key('rec-bad')), findsNothing);
      expect(find.byKey(const Key('dash-next-game')), findsOneWidget);
    });

    testWidgets('tapping a card opens its page', (tester) async {
      await pump(tester);
      await tester.tap(find.byKey(const Key('rec-bad')));
      await tester.pumpAndSettle();

      expect(find.byType(OpenPlayDetailPage), findsOneWidget);
    });

    testWidgets('See all goes to Open Play', (tester) async {
      final container = await pump(tester);
      await tester.tap(find.byKey(const Key('dash-see-all-games')));
      expect(container.read(homeTabProvider), AppTab.openPlay);
    });

    testWidgets('says so when there is nothing to join, and offers to host', (tester) async {
      games.games = [];
      await pump(tester);

      expect(find.text('No games to join right now'), findsOneWidget);
      expect(find.byKey(const Key('dash-host-game')), findsOneWidget);
    });

    testWidgets('a list that cannot be loaded says so, and Try again recovers', (tester) async {
      games.fetchError = StateError('offline');
      await pump(tester);
      expect(find.text('Could not load games.'), findsOneWidget);

      games.fetchError = null;
      await tester.tap(find.byKey(const Key('dash-games-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rec-bad')), findsOneWidget);
    });

    testWidgets('while loading, grey placeholders stand where the cards will be', (tester) async {
      games.fetchHold = null;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final hold = Future<void>.delayed(const Duration(seconds: 5));
      final slow = _SlowFetch(games, hold);
      final container = ProviderContainer(
        overrides: [
          openPlayRepositoryProvider.overrideWithValue(slow),
          chatRepositoryProvider.overrideWithValue(chats),
          chatStoreProvider.overrideWithValue(MemoryChatStore()),
          currentUserIdProvider.overrideWithValue('me'),
          nowProvider.overrideWith((ref) => Stream.value(now)),
          mySportsProvider.overrideWith((ref) async => mySports),
          myProfileProvider.overrideWith((ref) async => const Profile(id: 'me', username: 'ana', displayName: 'Ana')),
          conversationsProvider.overrideWith((ref) async => matches),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildTheme(),
            home: const Scaffold(body: DashboardTab()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(Skeleton), findsWidgets);
      expect(find.byKey(const Key('rec-bad')), findsNothing);

      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rec-bad')), findsOneWidget);
      expect(find.byType(Skeleton), findsNothing);
    });
  });

  group('matches', () {
    testWidgets('shows who I matched with, and opens the chat with them', (tester) async {
      await pump(tester);

      expect(find.byKey(const Key('match-u1')), findsOneWidget);
      expect(find.text('Rani'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('match-u1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('match-u1')));
      await tester.pumpAndSettle();
      expect(find.byType(ConversationPage), findsOneWidget);
    });

    testWidgets('with none yet, invites me to swipe', (tester) async {
      matches = [];
      final container = await pump(tester);

      expect(find.text('No matches yet'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('dash-find-people')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dash-find-people')));
      expect(container.read(homeTabProvider), AppTab.swipe);
    });

    testWidgets('a failure to load them is small and does not take the dashboard down', (tester) async {
      conversationsError = StateError('offline');
      await pump(tester);

      expect(find.text('Could not load your matches.'), findsOneWidget);
      expect(find.byKey(const Key('rec-bad')), findsOneWidget); // the rest is still there
    });
  });
}

/// Fetches answer only after [hold], to look at the screen meanwhile.
class _SlowFetch extends FakeOpenPlayRepository {
  _SlowFetch(FakeOpenPlayRepository base, this.delay) : super(games: base.games);

  final Future<void> delay;

  @override
  Future<List<OpenPlay>> fetchUpcoming({String? sport}) async {
    await delay;
    return super.fetchUpcoming(sport: sport);
  }
}
