import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/state/open_play_controller.dart';

import '../../support/fake_open_play_repository.dart';

void main() {
  late FakeOpenPlayRepository repo;
  late ProviderContainer container;

  Future<void> start() async {
    container = ProviderContainer(overrides: [openPlayRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
    container.listen(openPlayControllerProvider, (_, _) {}); // it auto-disposes; keep it alive
    await pumpEventQueue();
  }

  OpenPlayController controller() => container.read(openPlayControllerProvider.notifier);
  OpenPlayState state() => container.read(openPlayControllerProvider);
  OpenPlay shown(String id) => state().games.firstWhere((g) => g.id == id);

  setUp(() {
    repo = FakeOpenPlayRepository(
      games: [
        game('a', title: 'Evening doubles', players: 2, maxPlayers: 4),
        game('b', title: 'Last spot', players: 3, maxPlayers: 4),
        game('c', title: 'Run club', sportSlug: 'running', sportName: 'Running'),
      ],
    );
  });

  group('loading', () {
    test('loads the upcoming games when opened', () async {
      await start();
      expect(state().games.map((g) => g.id), ['a', 'b', 'c']);
      expect(state().loading, isFalse);
      expect(repo.fetchCalls, [null]);
    });

    test('a failed load says so, and reload recovers', () async {
      repo.fetchError = StateError('offline');
      await start();
      expect(state().error, isNotNull);
      expect(state().games, isEmpty);

      repo.fetchError = null;
      await controller().reload();
      expect(state().error, isNull);
      expect(state().games, hasLength(3));
    });

    test('choosing a sport asks for that sport only', () async {
      await start();
      await controller().setSport('running');

      expect(repo.fetchCalls.last, 'running');
      expect(state().sport, 'running');
      expect(state().games.map((g) => g.id), ['c']);

      await controller().setSport(null);
      expect(state().games, hasLength(3));
    });
  });

  group('joining', () {
    test('shows me in the game at once, before the server answers', () async {
      await start();
      repo.hold = Completer<void>();
      final done = controller().join('a');
      await pumpEventQueue();

      expect(shown('a').joined, isTrue);
      expect(shown('a').players, 3);
      expect(repo.joinCalls, ['a']);

      repo.hold!.complete();
      await done;
      expect(shown('a').joined, isTrue);
      expect(shown('a').players, 3);
      expect(state().message, isNull);
    });

    test('takes the real count from the server afterwards', () async {
      await start();
      // Someone else takes a slot while my request is on its way.
      repo.hold = Completer<void>();
      final done = controller().join('a');
      await pumpEventQueue();
      repo.games = [
        for (final g in repo.games)
          if (g.id == 'a') g.copyWith(players: 3) else g,
      ];

      repo.hold!.complete();
      await done;
      await pumpEventQueue();
      expect(shown('a').players, 4); // them + me + host
    });

    test('a dropped connection puts the game back and says so', () async {
      await start();
      repo.joinError = StateError('offline');
      await controller().join('a');

      expect(shown('a').joined, isFalse);
      expect(shown('a').players, 2);
      expect(state().message, isNotNull);
    });

    test('a game that filled up meanwhile says so and shows it as full', () async {
      await start();
      repo.joinError = const OpenPlayFailure(OpenPlayFailureKind.full, 'This game is full.');
      // The server's truth: someone took the last spot.
      repo.games = [
        for (final g in repo.games)
          if (g.id == 'b') g.copyWith(players: 4) else g,
      ];
      await controller().join('b');
      await pumpEventQueue();

      expect(state().message, 'This game is full.');
      expect(shown('b').joined, isFalse);
      expect(shown('b').players, 4);
      expect(shown('b').isFull, isTrue);
    });

    test('a game that already started disappears from the list', () async {
      await start();
      repo.joinError = const OpenPlayFailure(OpenPlayFailureKind.started, 'This game has already started.');
      repo.games = [
        for (final g in repo.games)
          if (g.id != 'a') g,
      ];
      await controller().join('a');
      await pumpEventQueue();

      expect(state().message, 'This game has already started.');
      expect(state().games.map((g) => g.id), ['b', 'c']);
    });

    test('tapping twice sends one request', () async {
      await start();
      repo.hold = Completer<void>();
      final first = controller().join('a');
      final second = controller().join('a');
      await pumpEventQueue();
      repo.hold!.complete();
      await Future.wait([first, second]);

      expect(repo.joinCalls, ['a']);
    });

    test('a game I am in, or that is full, sends nothing', () async {
      repo.games = [game('in', joined: true, players: 2), game('full', players: 4, maxPlayers: 4)];
      await start();
      await controller().join('in');
      await controller().join('full');
      await controller().join('missing');

      expect(repo.joinCalls, isEmpty);
    });

    test('a refresh that was already running does not undo a join', () async {
      await start();
      repo.fetchHold = Completer<void>();
      final refresh = controller().reload(); // answers with the state from before the join
      await pumpEventQueue();

      await controller().join('a'); // its own refresh also waits on fetchHold; the join itself is done
      repo.fetchHold!.complete();
      await refresh;
      await pumpEventQueue();

      expect(shown('a').joined, isTrue);
    });
  });

  group('leaving', () {
    setUp(() {
      repo.games = [
        game('a', title: 'Evening doubles', players: 3, maxPlayers: 4, joined: true),
        game('b', title: 'Not mine', players: 2, maxPlayers: 4),
      ];
    });

    test('shows me out of the game at once, before the server answers', () async {
      await start();
      repo.hold = Completer<void>();
      final done = controller().leave('a');
      await pumpEventQueue();

      expect(shown('a').joined, isFalse);
      expect(shown('a').players, 2);
      expect(repo.leaveCalls, ['a']);

      repo.hold!.complete();
      await done;
      expect(shown('a').joined, isFalse);
      expect(shown('a').players, 2);
      expect(state().message, isNull);
    });

    test('a dropped connection puts me back and says so', () async {
      await start();
      repo.leaveError = StateError('offline');
      await controller().leave('a');

      expect(shown('a').joined, isTrue);
      expect(shown('a').players, 3);
      expect(state().message, "Couldn't leave. Check your connection.");
    });

    test('a refusal puts me back with the reason', () async {
      await start();
      repo.leaveError = const OpenPlayFailure(
        OpenPlayFailureKind.host,
        "You're hosting this game, so you can't leave it.",
      );
      await controller().leave('a');
      await pumpEventQueue();

      expect(state().message, "You're hosting this game, so you can't leave it.");
      expect(shown('a').joined, isTrue);
    });

    test('tapping twice sends one request', () async {
      await start();
      repo.hold = Completer<void>();
      final first = controller().leave('a');
      await controller().leave('a');
      repo.hold!.complete();
      await first;

      expect(repo.leaveCalls, ['a']);
    });

    test('a game I am not in sends nothing', () async {
      await start();
      await controller().leave('b');
      await controller().leave('missing');

      expect(repo.leaveCalls, isEmpty);
    });

    test('joining again after leaving works', () async {
      await start();
      await controller().leave('a');
      await pumpEventQueue();
      await controller().join('a');
      await pumpEventQueue();

      expect(shown('a').joined, isTrue);
      expect(shown('a').players, 3);
    });
  });

  group('narrowing the list', () {
    final now = DateTime(2026, 11, 14, 10);

    test('Open, Full and Today narrow what was loaded, without asking the server again', () async {
      repo.games = [
        game('a', title: 'Evening doubles', players: 2, maxPlayers: 4, joined: true),
        game('b', title: 'Last spot', players: 4, maxPlayers: 4),
        game('c', title: 'Run club', sportSlug: 'running', sportName: 'Running'),
      ];
      await start();
      final fetches = repo.fetchCalls.length;

      await controller().setFilter(GameFilter.full);
      expect(state().visible(now).map((g) => g.id), ['b']);

      await controller().setFilter(GameFilter.open);
      expect(state().visible(now).map((g) => g.id), ['a', 'c']);

      controller().setQuery('run');
      expect(state().visible(now).map((g) => g.id), ['c']); // chip and search apply together
      expect(state().games, hasLength(3)); // nothing was thrown away
      expect(repo.fetchCalls, hasLength(fetches));
    });

    test('My Games asks the server for my games, and leaving it asks for all of them again', () async {
      repo.games = [game('a', joined: true), game('b'), game('c')];
      await start();
      expect(repo.fetchMine, [false]);

      await controller().setFilter(GameFilter.mine);
      expect(repo.fetchMine.last, isTrue);
      expect(state().games.map((g) => g.id), ['a']);
      expect(state().visible(now).map((g) => g.id), ['a']);

      await controller().setFilter(GameFilter.all);
      expect(repo.fetchMine.last, isFalse);
      expect(state().games.map((g) => g.id), ['a', 'b', 'c']);
    });

    test('switching between chips that are not My Games does not ask again', () async {
      repo.games = [game('a')];
      await start();
      final fetches = repo.fetchMine.length;

      await controller().setFilter(GameFilter.today);
      await controller().setFilter(GameFilter.open);
      await controller().setFilter(GameFilter.mine); // this one does
      await controller().setFilter(GameFilter.mine); // picking the same chip again does not

      expect(repo.fetchMine.length, fetches + 1);
    });

    test('a game of mine beyond what the server lists for everyone is found under My Games', () async {
      repo.listLimit = 2;
      repo.games = [game('a'), game('b'), game('far', joined: true)];
      await start();
      expect(state().games.map((g) => g.id), ['a', 'b']); // the list is cut before it reaches 'far'

      await controller().setFilter(GameFilter.mine);

      expect(state().visible(now).map((g) => g.id), ['far']);
    });

    test('a game I joined shows under My Games', () async {
      repo.games = [game('a', players: 1, maxPlayers: 4)];
      await start();
      await controller().join('a');

      await controller().setFilter(GameFilter.mine);

      expect(state().visible(now).map((g) => g.id), ['a']);
    });

    test('My Games with a sport chosen keeps both', () async {
      repo.games = [
        game('a', joined: true),
        game('b', joined: true, sportSlug: 'running', sportName: 'Running'),
        game('c', sportSlug: 'running', sportName: 'Running'),
      ];
      await start();
      await controller().setSport('running');
      await controller().setFilter(GameFilter.mine);

      expect(state().visible(now).map((g) => g.id), ['b']);
    });

    test('a failed load under My Games says so and Try again keeps the chip', () async {
      repo.games = [game('a', joined: true)];
      await start();
      repo.fetchError = StateError('offline');
      await controller().setFilter(GameFilter.mine);
      expect(state().error, isNotNull);

      repo.fetchError = null;
      await controller().reload();

      expect(state().filter, GameFilter.mine);
      expect(state().visible(now).map((g) => g.id), ['a']);
    });
  });

  group('managing my game', () {
    Future<String?> update({String title = 'Doubles night'}) => controller().update(
      'a',
      title: title,
      startsAt: DateTime.utc(2026, 11, 20, 9),
      venue: 'GOR Senayan',
      maxPlayers: 6,
    );

    test('an edit is sent, then the list shows the new details', () async {
      await start();
      final error = await update();
      await pumpEventQueue();

      expect(error, isNull);
      expect(repo.updateCalls.single.id, 'a');
      expect(shown('a').title, 'Doubles night');
      expect(shown('a').maxPlayers, 6);
    });

    test('a refusal comes back as text and the list stays as it was', () async {
      await start();
      repo.manageError = const OpenPlayFailure(
        OpenPlayFailureKind.invalid,
        'More players have already joined than that.',
      );

      expect(await update(), 'More players have already joined than that.');
      expect(shown('a').title, 'Evening doubles');
    });

    test('a dropped connection says so', () async {
      await start();
      repo.manageError = StateError('offline');

      expect(await update(), "Couldn't save the changes. Check your connection.");
    });

    test('cancelling removes the game from the list', () async {
      await start();
      final error = await controller().cancel('a');
      await pumpEventQueue();

      expect(error, isNull);
      expect(repo.cancelCalls, ['a']);
      expect(state().games.map((g) => g.id), ['b', 'c']);
    });

    test('a refused cancel keeps the game and says why', () async {
      await start();
      repo.manageError = const OpenPlayFailure(OpenPlayFailureKind.started, 'This game has already started.');

      expect(await controller().cancel('a'), 'This game has already started.');
      expect(state().games.map((g) => g.id), contains('a'));
    });

    test('a dropped connection while cancelling keeps the game and says so', () async {
      await start();
      repo.manageError = StateError('offline');

      expect(await controller().cancel('a'), "Couldn't cancel the game. Check your connection.");
      expect(state().games.map((g) => g.id), contains('a'));
    });
  });

  group('creating', () {
    Future<String?> create({String title = 'Sunday smash'}) => controller().create(
      sport: 'badminton',
      title: title,
      startsAt: DateTime.utc(2026, 11, 15, 9),
      venue: 'GOR Senayan',
      maxPlayers: 6,
    );

    test('sends the details, then shows the new game in the list', () async {
      await start();
      final error = await create();
      await pumpEventQueue();

      expect(error, isNull);
      expect(repo.createCalls.single.title, 'Sunday smash');
      expect(state().games.map((g) => g.title), contains('Sunday smash'));
      expect(state().games.firstWhere((g) => g.title == 'Sunday smash').joined, isTrue);
    });

    test('a refusal comes back as text for the form and the list stays as it was', () async {
      await start();
      repo.createError = const OpenPlayFailure(OpenPlayFailureKind.invalid, 'The start time must be in the future.');

      expect(await create(), 'The start time must be in the future.');
      expect(state().games, hasLength(3));
    });

    test('a dropped connection says so', () async {
      await start();
      repo.createError = StateError('offline');

      expect(await create(), "Couldn't create the game. Check your connection.");
    });
  });
}
