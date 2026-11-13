import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/open_play/data/game_chat_repository.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/create_open_play_page.dart';
import 'package:sportify/features/open_play/ui/game_chat_page.dart';
import 'package:sportify/features/open_play/ui/open_play_detail_page.dart';
import 'package:sportify/features/open_play/ui/open_play_tab.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';

import '../../support/fake_game_chat_repository.dart';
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
          gameChatRepositoryProvider.overrideWithValue(FakeGameChatRepository()),
          chatStoreProvider.overrideWithValue(MemoryChatStore()),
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
    expect(tester.widget<Text>(find.byKey(const Key('detail-host'))).data, 'Rani');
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
    expect(find.text('Join Now'), findsOneWidget);
    expect(find.text('2 of 4 players'), findsWidgets);
  });

  group('as the host', () {
    setUp(() {
      repo.games = [game('a', title: 'Evening doubles', players: 3, maxPlayers: 4, joined: true)];
      repo.participants['a'] = const [Participant(id: 'host-1', displayName: 'Rani', username: 'dev_rani')];
    });

    Finder edit() => find.byKey(const Key('detail-edit'));
    Finder cancel() => find.byKey(const Key('detail-cancel'));

    testWidgets('I can edit or cancel, not leave or join', (tester) async {
      await openDetail(tester, me: 'host-1');

      expect(edit(), findsOneWidget);
      expect(cancel(), findsOneWidget);
      expect(action(), findsNothing);
      expect(find.text('Leave game'), findsNothing);
    });

    testWidgets('other people do not get those buttons', (tester) async {
      await openDetail(tester, me: 'someone-else');

      expect(edit(), findsNothing);
      expect(cancel(), findsNothing);
    });

    testWidgets('Keep game closes the question and cancels nothing', (tester) async {
      await openDetail(tester, me: 'host-1');
      await tester.tap(cancel());
      await tester.pumpAndSettle();

      expect(find.text('Cancel this game?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancel-keep')));
      await tester.pumpAndSettle();

      expect(repo.cancelCalls, isEmpty);
      expect(find.byType(OpenPlayDetailPage), findsOneWidget);
    });

    testWidgets('cancelling asks first, then removes the game and goes back to the list', (tester) async {
      await openDetail(tester, me: 'host-1');
      await tester.tap(cancel());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cancel-confirm')));
      await tester.pumpAndSettle();

      expect(repo.cancelCalls, ['a']);
      expect(find.byType(OpenPlayDetailPage), findsNothing);
      expect(find.text('Game cancelled.'), findsOneWidget);
      expect(find.text('Evening doubles'), findsNothing);
    });

    testWidgets('a refused cancel says why and stays on the game', (tester) async {
      repo.manageError = const OpenPlayFailure(OpenPlayFailureKind.started, 'This game has already started.');
      await openDetail(tester, me: 'host-1');
      await tester.tap(cancel());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('cancel-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('This game has already started.'), findsOneWidget);
      expect(find.byType(OpenPlayDetailPage), findsOneWidget);
    });

    testWidgets('Edit opens the form with the game filled in, the sport locked and a floor on players', (tester) async {
      await openDetail(tester, me: 'host-1');
      await tester.tap(edit());
      await tester.pumpAndSettle();

      String typed(String key) => tester
          .widget<EditableText>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(EditableText)))
          .controller
          .text;
      expect(find.byType(CreateOpenPlayPage), findsOneWidget);
      expect(typed('create-title'), 'Evening doubles');
      expect(typed('create-venue'), 'GOR Senayan');
      expect(find.text('Badminton'), findsWidgets);
      expect(tester.widget<Text>(find.byKey(const Key('create-players'))).data, '4');

      // 3 people are in, so 4 can go down to 3 and no further.
      await tester.tap(find.byKey(const Key('create-players-minus')));
      await tester.pump();
      expect(tester.widget<Text>(find.byKey(const Key('create-players'))).data, '3');
      expect(tester.widget<IconButton>(find.byKey(const Key('create-players-minus'))).onPressed, isNull);
    });

    testWidgets('saving sends the changes, closes the form and shows them', (tester) async {
      await openDetail(tester, me: 'host-1');
      await tester.tap(edit());
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('create-title')), '  Doubles night  ');
      await tester.ensureVisible(find.byKey(const Key('create-submit')));
      await tester.tap(find.byKey(const Key('create-submit')));
      await tester.pumpAndSettle();

      final call = repo.updateCalls.single;
      expect((call.id, call.title, call.venue, call.maxPlayers), ('a', 'Doubles night', 'GOR Senayan', 4));
      expect(call.startsAt.toUtc(), DateTime.utc(2026, 11, 14, 11)); // same moment, whatever the phone's zone
      expect(find.byType(CreateOpenPlayPage), findsNothing);
      expect(find.text('Doubles night'), findsOneWidget);
      expect(find.text('Game updated.'), findsOneWidget);
    });

    testWidgets('a refusal stays on the form with the reason', (tester) async {
      repo.manageError = const OpenPlayFailure(OpenPlayFailureKind.invalid, 'The start time must be in the future.');
      await openDetail(tester, me: 'host-1');
      await tester.tap(edit());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('create-submit')));
      await tester.tap(find.byKey(const Key('create-submit')));
      await tester.pumpAndSettle();

      expect(find.byType(CreateOpenPlayPage), findsOneWidget);
      expect(find.byKey(const Key('create-error')), findsOneWidget);
    });
  });

  group('game chat', () {
    Finder chat() => find.byKey(const Key('detail-chat'));

    testWidgets('a player in the game can open its chat', (tester) async {
      repo.games = [game('a', title: 'Evening doubles', players: 3, maxPlayers: 4, joined: true)];
      await openDetail(tester);

      await tester.tap(chat());
      await tester.pumpAndSettle();

      expect(find.byType(GameChatPage), findsOneWidget);
      expect(find.text('Say hi to the team'), findsOneWidget);
    });

    testWidgets('the host can open it too', (tester) async {
      repo.games = [game('a', title: 'Evening doubles', players: 3, maxPlayers: 4, joined: true)];
      await openDetail(tester, me: 'host-1');
      expect(chat(), findsOneWidget);
    });

    testWidgets('someone who has not joined does not get the chat', (tester) async {
      await openDetail(tester); // 'a' is not joined in setUp
      expect(chat(), findsNothing);
    });

    testWidgets('joining the game makes the chat appear', (tester) async {
      await openDetail(tester);
      expect(chat(), findsNothing);

      await tester.tap(action()); // Join game
      await tester.pumpAndSettle();
      expect(chat(), findsOneWidget);
    });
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
