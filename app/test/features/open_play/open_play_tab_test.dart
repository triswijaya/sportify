import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/open_play_tab.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';

import '../../support/fake_open_play_repository.dart';

void main() {
  late FakeOpenPlayRepository repo;

  Future<void> pumpTab(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          openPlayRepositoryProvider.overrideWithValue(repo),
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
    expect(find.text('2 of 4 players'), findsOneWidget);
    expect(find.text('Badminton'), findsWidgets);
    expect(find.text(formatStart(DateTime.utc(2026, 11, 14, 11).toLocal())), findsOneWidget);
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

    expect(find.text('3 of 4 players'), findsOneWidget); // before the server answered
    expect(find.text('Joined'), findsOneWidget);
    expect(tester.widget<FilledButton>(join('a')).onPressed, isNull);

    repo.hold!.complete();
    await tester.pumpAndSettle();
    expect(find.text('3 of 4 players'), findsOneWidget);
    expect(find.text('Joined'), findsOneWidget);
  });

  testWidgets('a full game shows Full and cannot be joined', (tester) async {
    repo.games = [game('b', players: 4, maxPlayers: 4)];
    await pumpTab(tester);

    expect(find.text('Full'), findsOneWidget);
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
    expect(find.text('Full'), findsOneWidget);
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
}
