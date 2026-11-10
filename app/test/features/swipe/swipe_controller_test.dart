import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/swipe/data/candidate.dart';
import 'package:sportify/features/swipe/data/swipe_repository.dart';
import 'package:sportify/features/swipe/state/swipe_controller.dart';

import '../../support/candidates.dart';
import '../../support/fake_swipe_repository.dart';

void main() {
  late FakeSwipeRepository repo;
  late ProviderContainer container;

  /// Starts the controller and waits for the first load to finish.
  Future<void> start(List<List<Candidate>> batches) async {
    repo = FakeSwipeRepository(batches: batches);
    container = ProviderContainer(overrides: [swipeRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
    container.listen(swipeControllerProvider, (_, _) {}); // it auto-disposes; keep it alive
    await pumpEventQueue();
  }

  SwipeController controller() => container.read(swipeControllerProvider.notifier);
  SwipeState state() => container.read(swipeControllerProvider);
  List<String> ids() => state().deck.map((c) => c.id).toList();

  group('loading', () {
    test('starts loading, then holds the first batch', () async {
      repo = FakeSwipeRepository(batches: [
        [candidate('a'), candidate('b')],
      ]);
      container = ProviderContainer(overrides: [swipeRepositoryProvider.overrideWithValue(repo)]);
      addTearDown(container.dispose);
      container.listen(swipeControllerProvider, (_, _) {});

      expect(state().loading, isTrue);
      expect(state().deck, isEmpty);

      await pumpEventQueue();
      expect(state().loading, isFalse);
      expect(ids(), ['a', 'b']);
    });

    test('an empty first batch means everyone has been seen', () async {
      await start([]);
      expect(state().deck, isEmpty);
      expect(state().exhausted, isTrue);
      expect(state().loading, isFalse);
    });

    test('a failed load is reported and can be retried', () async {
      repo = FakeSwipeRepository()..fetchError = StateError('offline');
      container = ProviderContainer(overrides: [swipeRepositoryProvider.overrideWithValue(repo)]);
      addTearDown(container.dispose);
      container.listen(swipeControllerProvider, (_, _) {});
      await pumpEventQueue();

      expect(state().error, isNotNull);
      expect(state().loading, isFalse);

      repo
        ..fetchError = null
        ..batches.add([candidate('a')]);
      await controller().reload();
      expect(state().error, isNull);
      expect(ids(), ['a']);
    });
  });

  group('swiping is optimistic', () {
    test('the card leaves the deck at once, before the server answers', () async {
      await start([
        [candidate('a'), candidate('b')],
      ]);
      repo.hold = Completer<void>();

      final pending = controller().swipeTop(SwipeChoice.like);
      await pumpEventQueue();

      expect(ids(), ['b']); // gone from the screen while the request is still open
      expect(repo.swipeCalls.single, (id: 'a', choice: SwipeChoice.like));

      repo.hold!.complete();
      await pending;
      expect(ids(), ['b']);
    });

    test('a pass is sent as a pass', () async {
      await start([
        [candidate('a')],
      ]);
      await controller().swipeTop(SwipeChoice.pass);
      expect(repo.swipeCalls.single.choice, SwipeChoice.pass);
    });

    test('swiping an empty deck does nothing', () async {
      await start([]);
      await controller().swipeTop(SwipeChoice.like);
      expect(repo.swipeCalls, isEmpty);
    });
  });

  group('matches', () {
    test('a like that the server says matched shows the match', () async {
      await start([
        [candidate('a', name: 'Rani')],
      ]);
      repo.matches.add('a');
      await controller().swipeTop(SwipeChoice.like);

      expect(state().match?.displayName, 'Rani');
    });

    test('a like that did not match shows nothing', () async {
      await start([
        [candidate('a')],
      ]);
      await controller().swipeTop(SwipeChoice.like);
      expect(state().match, isNull);
    });

    test('a pass never shows a match, even on someone you already match with', () async {
      await start([
        [candidate('a')],
      ]);
      repo.matches.add('a'); // the server answers "matched" for an existing match
      await controller().swipeTop(SwipeChoice.pass);
      expect(state().match, isNull);
    });

    test('the match can be dismissed', () async {
      await start([
        [candidate('a')],
      ]);
      repo.matches.add('a');
      await controller().swipeTop(SwipeChoice.like);
      controller().dismissMatch();
      expect(state().match, isNull);
    });
  });

  group('rollback when the server refuses', () {
    test('the card comes back on top, with a message', () async {
      await start([
        [candidate('a'), candidate('b')],
      ]);
      repo.swipeError = StateError('offline');
      await controller().swipeTop(SwipeChoice.like);

      expect(ids(), ['a', 'b']);
      expect(state().message, contains('Try again'));
      expect(state().match, isNull);
    });

    test('only the failed card returns when several swipes are in flight', () async {
      await start([
        [candidate('a'), candidate('b'), candidate('c')],
      ]);
      final first = Completer<void>();
      repo.hold = first;
      final swipeA = controller().swipeTop(SwipeChoice.like); // waits
      await pumpEventQueue();

      repo
        ..hold = null
        ..matches.add('b');
      await controller().swipeTop(SwipeChoice.like); // b succeeds at once and matches
      expect(ids(), ['c']);
      expect(state().match?.id, 'b');

      repo.swipeError = StateError('offline');
      first.complete(); // a now fails
      await swipeA;

      expect(ids(), ['a', 'c']); // a is back on top; b stays swiped
    });

    test('the message goes away on the next action', () async {
      await start([
        [candidate('a'), candidate('b')],
      ]);
      repo.swipeError = StateError('offline');
      await controller().swipeTop(SwipeChoice.like);
      expect(state().message, isNotNull);

      repo.swipeError = null;
      await controller().swipeTop(SwipeChoice.like);
      expect(state().message, isNull);
    });
  });

  group('refilling', () {
    test('asks for more when the deck runs low', () async {
      await start([
        [for (var i = 0; i < 6; i++) candidate('p$i')],
        [candidate('q0'), candidate('q1')],
      ]);
      expect(repo.fetchCalls, hasLength(1));

      await controller().swipeTop(SwipeChoice.pass); // 5 left, still enough
      await pumpEventQueue();
      expect(repo.fetchCalls, hasLength(1));

      await controller().swipeTop(SwipeChoice.pass); // 4 left, time to refill
      await pumpEventQueue();
      expect(repo.fetchCalls, hasLength(2));
      expect(ids(), ['p2', 'p3', 'p4', 'p5', 'q0', 'q1']);
    });

    test('never lists someone twice, including people whose swipe is still in flight', () async {
      await start([
        [candidate('a'), candidate('b')],
        [candidate('a'), candidate('b'), candidate('c')], // the server has not recorded a's swipe yet
      ]);
      repo.hold = Completer<void>();
      unawaited(controller().swipeTop(SwipeChoice.like)); // a is in flight, deck is now [b]
      await pumpEventQueue();

      expect(ids(), ['b', 'c']); // a is not added back; b is not duplicated
      repo.hold!.complete();
    });

    test('does not start a second load while one is running', () async {
      await start([
        [for (var i = 0; i < 4; i++) candidate('p$i')],
      ]);
      expect(repo.fetchCalls, hasLength(1));

      // Three quick swipes while the deck is low must trigger one refill, not three.
      await controller().swipeTop(SwipeChoice.pass);
      await controller().swipeTop(SwipeChoice.pass);
      await controller().swipeTop(SwipeChoice.pass);
      await pumpEventQueue();
      expect(repo.fetchCalls.length, lessThanOrEqualTo(2));
    });

    test('shows the empty state once the server has nobody new', () async {
      await start([
        [candidate('a')],
      ]);
      await controller().swipeTop(SwipeChoice.pass);
      await pumpEventQueue();

      expect(state().deck, isEmpty);
      expect(state().exhausted, isTrue);
    });
  });

  group('sport filter', () {
    test('choosing a sport reloads the deck for that sport', () async {
      await start([
        [candidate('a'), candidate('b')],
        [candidate('t1')],
      ]);

      await controller().setSport('tennis');
      expect(repo.fetchCalls.last.sport, 'tennis');
      expect(state().sport, 'tennis');
      expect(ids(), ['t1']);
    });

    test('choosing "all" clears the filter', () async {
      await start([
        [candidate('a')],
        [candidate('t1')],
        [candidate('a')],
      ]);
      await controller().setSport('tennis');
      await controller().setSport(null);

      expect(repo.fetchCalls.last.sport, isNull);
      expect(state().sport, isNull);
    });

    test('people left in the old deck come back when the filter is cleared', () async {
      await start([
        [candidate('a'), candidate('b')],
        [candidate('t1')],
        [candidate('a'), candidate('b'), candidate('t1')],
      ]);
      await controller().setSport('tennis'); // a and b were never swiped, only hidden
      await controller().setSport(null);

      expect(ids(), ['a', 'b', 't1']);
    });
  });
}
