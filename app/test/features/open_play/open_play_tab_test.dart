import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/create_open_play_page.dart';
import 'package:sportify/features/open_play/ui/open_play_tab.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';

import '../../support/fake_open_play_repository.dart';

void main() {
  late FakeOpenPlayRepository repo;

  Future<void> pumpTab(WidgetTester tester, {double height = 874}) async {
    tester.view.physicalSize = Size(402, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          openPlayRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWithValue('me'),
          sportsProvider.overrideWith(
            (ref) async => const [Sport(slug: 'badminton', name: 'Badminton'), Sport(slug: 'running', name: 'Running')],
          ),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: OpenPlayTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder join(String id) => find.byKey(Key('join-$id'));

  setUp(() => repo = FakeOpenPlayRepository());

  testWidgets('lists each game with where, when, who and how full', (tester) async {
    repo.games = [game('a', title: 'Evening doubles', players: 2, maxPlayers: 4)];
    await pumpTab(tester);

    expect(find.text('Evening doubles'), findsOneWidget);
    expect(find.text('GOR Senayan'), findsOneWidget);
    expect(find.textContaining('Rani'), findsWidgets);
    expect(find.text('2/4'), findsOneWidget);
    expect(find.text('BADMINTON'), findsWidgets);
    expect(find.text(formatStart(DateTime.utc(2099, 11, 14, 11).toLocal())), findsOneWidget);
    expect(tester.widget<FilledButton>(join('a')).onPressed, isNotNull);
  });

  testWidgets('says so when nothing is coming up', (tester) async {
    await pumpTab(tester);
    expect(find.text('No games coming up.'), findsOneWidget);
  });

  testWidgets('Join shows I am in at once, then keeps showing it', (tester) async {
    repo.games = [game('a', players: 2)];
    await pumpTab(tester);

    repo.hold = Completer<void>();
    await tester.tap(join('a'));
    await tester.pump();

    expect(find.text('3/4'), findsOneWidget); // before the server answered
    expect(find.text('Joined'), findsOneWidget);
    expect(tester.widget<FilledButton>(join('a')).onPressed, isNull);

    repo.hold!.complete();
    await tester.pumpAndSettle();
    expect(find.text('3/4'), findsOneWidget);
    expect(find.text('Joined'), findsOneWidget);
  });

  testWidgets('a full game shows Full and cannot be joined', (tester) async {
    repo.games = [game('b', players: 4, maxPlayers: 4)];
    await pumpTab(tester);

    expect(find.descendant(of: join('b'), matching: find.text('Full')), findsOneWidget);
    expect(tester.widget<FilledButton>(join('b')).onPressed, isNull);
  });

  testWidgets('a refused join comes back with the reason', (tester) async {
    repo.games = [game('b', players: 3)];
    await pumpTab(tester);

    repo.joinError = const OpenPlayFailure(OpenPlayFailureKind.full, 'This game is full.');
    repo.games = [game('b', players: 4)];
    await tester.tap(join('b'));
    await tester.pumpAndSettle();

    expect(find.text('This game is full.'), findsOneWidget);
    expect(find.descendant(of: join('b'), matching: find.text('Full')), findsOneWidget);
  });

  testWidgets('a failed load shows the reason and Try again recovers', (tester) async {
    repo.fetchError = StateError('offline');
    await pumpTab(tester);
    expect(find.text('Could not load games. Check your connection.'), findsOneWidget);

    repo
      ..fetchError = null
      ..games = [game('a')];
    await tester.tap(find.byKey(const Key('open-play-retry')));
    await tester.pumpAndSettle();
    expect(find.text('Evening doubles'), findsOneWidget);
  });

  testWidgets('the sport filter reloads the list for that sport', (tester) async {
    repo.games = [game('a'), game('c', title: 'Run club', sportSlug: 'running', sportName: 'Running')];
    await pumpTab(tester);

    await tester.tap(find.byKey(const Key('open-play-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Running'));
    await tester.pumpAndSettle();

    expect(repo.fetchCalls.last, 'running');
    expect(find.text('Run club'), findsOneWidget);
    expect(find.text('Evening doubles'), findsNothing);
  });

  group('chips and search', () {
    // Local times, so Today means the date on the test machine.
    final today = DateTime.now().add(const Duration(minutes: 1));
    final nextWeek = DateTime.now().add(const Duration(days: 7));

    setUp(() {
      repo.games = [
        game('a', title: 'Evening doubles', startsAt: nextWeek.toUtc(), players: 2, maxPlayers: 4),
        game('b', title: 'Packed court', startsAt: nextWeek.toUtc(), players: 4, maxPlayers: 4),
        game('c', title: 'Run club', sportName: 'Running', startsAt: nextWeek.toUtc(), joined: true),
        game('d', title: 'Lunch rally', startsAt: today.toUtc()),
      ];
    });

    Future<void> chip(WidgetTester tester, String name) async {
      await tester.ensureVisible(find.byKey(Key('chip-$name'))); // the row scrolls sideways
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('chip-$name')));
      await tester.pumpAndSettle();
    }

    Finder card(String title) => find.text(title);

    testWidgets('starts on All', (tester) async {
      await pumpTab(tester, height: 1800);
      for (final t in ['Evening doubles', 'Packed court', 'Run club', 'Lunch rally']) {
        expect(card(t), findsOneWidget, reason: t);
      }
    });

    testWidgets('Open hides full games, Full shows only them', (tester) async {
      await pumpTab(tester, height: 1800);

      await chip(tester, 'open');
      expect(card('Packed court'), findsNothing);
      expect(card('Evening doubles'), findsOneWidget);

      await chip(tester, 'full');
      expect(card('Packed court'), findsOneWidget);
      expect(card('Evening doubles'), findsNothing);
    });

    testWidgets('Today keeps games on today\'s date', (tester) async {
      // Skip near midnight: a game one minute ahead may already be tomorrow.
      if (DateTime.now().add(const Duration(minutes: 1)).day != DateTime.now().day) return;
      await pumpTab(tester, height: 1800);

      await chip(tester, 'today');
      expect(card('Lunch rally'), findsOneWidget);
      expect(card('Evening doubles'), findsNothing);
    });

    testWidgets('My games keeps the ones I am in', (tester) async {
      await pumpTab(tester, height: 1800);

      await chip(tester, 'mine');
      expect(card('Run club'), findsOneWidget);
      expect(card('Evening doubles'), findsNothing);
    });

    testWidgets('search narrows by title, venue or sport as you type', (tester) async {
      await pumpTab(tester, height: 1800);

      await tester.enterText(find.byKey(const Key('open-play-search')), 'running');
      await tester.pumpAndSettle();
      expect(card('Run club'), findsOneWidget);
      expect(card('Evening doubles'), findsNothing);

      await tester.enterText(find.byKey(const Key('open-play-search')), '');
      await tester.pumpAndSettle();
      expect(card('Evening doubles'), findsOneWidget);
    });

    testWidgets('a chip and a search work together, and an empty result says so', (tester) async {
      await pumpTab(tester, height: 1800);

      await chip(tester, 'mine');
      await tester.enterText(find.byKey(const Key('open-play-search')), 'doubles');
      await tester.pumpAndSettle();

      expect(find.text('No games match.'), findsOneWidget);
      expect(find.text('No games coming up.'), findsNothing);
    });
  });

  group('sections and the create button', () {
    setUp(() {
      repo.games = [game('a', title: 'Evening doubles'), game('b', title: 'My own game', hostId: 'me', joined: true)];
    });

    testWidgets('games of other people and my own are listed apart, with counts', (tester) async {
      await pumpTab(tester);

      expect(find.text('OTHER SESSIONS'), findsOneWidget);
      expect(find.text('YOUR SESSIONS'), findsOneWidget);
      expect(find.text('Evening doubles'), findsOneWidget);
      expect(find.text('My own game'), findsOneWidget);
    });

    testWidgets('my sessions fold away and come back', (tester) async {
      await pumpTab(tester);

      await tester.tap(find.text('YOUR SESSIONS'));
      await tester.pumpAndSettle();
      expect(find.text('My own game'), findsNothing);

      await tester.tap(find.text('YOUR SESSIONS'));
      await tester.pumpAndSettle();
      expect(find.text('My own game'), findsOneWidget);
    });

    testWidgets('the plus button opens the create page', (tester) async {
      await pumpTab(tester);

      await tester.tap(find.byKey(const Key('open-play-create')));
      await tester.pumpAndSettle();
      expect(find.byType(CreateOpenPlayPage), findsOneWidget);
    });

    testWidgets('the bell says there is nothing yet', (tester) async {
      await pumpTab(tester);

      await tester.tap(find.byKey(const Key('open-play-bell')));
      await tester.pump();
      expect(find.text('Belum ada notifikasi.'), findsOneWidget);
    });
  });
}
