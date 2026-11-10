import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/open_play_detail_page.dart';
import 'package:sportify/features/open_play/ui/open_play_tab.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';

import '../../support/fake_open_play_repository.dart';

void main() {
  late FakeOpenPlayRepository repo;

  Future<void> openDetail(WidgetTester tester, {String me = 'me', String gameId = 'a'}) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          openPlayRepositoryProvider.overrideWithValue(repo),
          currentUserIdProvider.overrideWithValue(me),
          sportsProvider.overrideWith((ref) async => const [Sport(slug: 'badminton', name: 'Badminton')]),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: OpenPlayTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('open-$gameId')));
    await tester.pumpAndSettle();
  }

  Finder action() => find.byKey(const Key('detail-action'));

  setUp(() {
    repo = FakeOpenPlayRepository(
      games: [
        game('a', title: 'Evening doubles', players: 2, maxPlayers: 4),
        game('full', title: 'Packed', players: 2, maxPlayers: 2),
      ],
    );
    repo.participants['a'] = const [
      Participant(id: 'host-1', displayName: 'Rani', username: 'dev_rani'),
      Participant(id: 'u2', displayName: 'Dimas', username: 'dev_dimas'),
    ];
  });

  testWidgets('tapping a card opens the game with who is in it, the host marked', (tester) async {
    await openDetail(tester);

    expect(find.byType(OpenPlayDetailPage), findsOneWidget);
    expect(find.text('Evening doubles'), findsOneWidget);
    expect(find.text('GOR Senayan'), findsOneWidget);
    expect(find.text('Hosted by Rani'), findsOneWidget);
    expect(find.byKey(const Key('detail-count')), findsOneWidget);
    expect(find.text('2 of 4 players'), findsWidgets);
    expect(find.text('@dev_rani'), findsOneWidget);
    expect(find.text('@dev_dimas'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('player-host-1')), matching: find.text('Host')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('player-u2')), matching: find.text('Host')), findsNothing);
  });

  testWidgets('the Join button on the card joins without opening the game', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          openPlayRepositoryProvider.overrideWithValue(repo),
          sportsProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          theme: buildTheme(),
          home: const Scaffold(body: OpenPlayTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('join-a')));
    await tester.pumpAndSettle();

    expect(repo.joinCalls, ['a']);
    expect(find.byType(OpenPlayDetailPage), findsNothing);
  });

  testWidgets('joining from the page flips the button to Leave and reloads the players', (tester) async {
    await openDetail(tester);
    final loadsBefore = repo.participantsCalls.length;

    await tester.tap(action());
    await tester.pumpAndSettle();

    expect(repo.joinCalls, ['a']);
    expect(find.text('Leave game'), findsOneWidget);
    expect(find.text('3 of 4 players'), findsWidgets);
    expect(repo.participantsCalls.length, greaterThan(loadsBefore));
  });

  testWidgets('leaving asks first; Stay changes nothing, Leave gives up the slot', (tester) async {
    repo.games = [game('a', title: 'Evening doubles', players: 3, maxPlayers: 4, joined: true)];
    await openDetail(tester);
    expect(find.text('Leave game'), findsOneWidget);

    await tester.tap(action());
    await tester.pumpAndSettle();
    expect(find.text('Leave this game?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('leave-cancel')));
    await tester.pumpAndSettle();
    expect(repo.leaveCalls, isEmpty);

    await tester.tap(action());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('leave-confirm')));
    await tester.pumpAndSettle();

    expect(repo.leaveCalls, ['a']);
    expect(find.text('Join game'), findsOneWidget);
    expect(find.text('2 of 4 players'), findsWidgets);
  });

  testWidgets('the host cannot leave their own game', (tester) async {
    repo.games = [game('a', title: 'Evening doubles', players: 2, maxPlayers: 4, joined: true)];
    await openDetail(tester, me: 'host-1');

    expect(find.text("You're hosting"), findsOneWidget);
    expect(tester.widget<FilledButton>(action()).onPressed, isNull);
  });

  testWidgets('a full game I am not in shows Full and cannot be joined', (tester) async {
    await openDetail(tester, gameId: 'full');

    expect(find.text('Full'), findsWidgets);
    expect(tester.widget<FilledButton>(action()).onPressed, isNull);
  });

  testWidgets('players that cannot be loaded show Try again, and it recovers', (tester) async {
    repo.participantsError = StateError('offline');
    await openDetail(tester);
    expect(find.text('Could not load the players.'), findsOneWidget);

    repo.participantsError = null;
    await tester.tap(find.byKey(const Key('participants-retry')));
    await tester.pumpAndSettle();
    expect(find.text('@dev_dimas'), findsOneWidget);
  });

  testWidgets('a game that disappears while the page is open says so', (tester) async {
    await openDetail(tester);
    repo.joinError = const OpenPlayFailure(OpenPlayFailureKind.started, 'This game has already started.');
    repo.games = []; // the server no longer lists it

    await tester.tap(action());
    await tester.pumpAndSettle();

    expect(find.text('This game is no longer available.'), findsOneWidget);
  });
}
