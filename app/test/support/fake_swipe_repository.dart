import 'dart:async';

import 'package:sportify/features/swipe/data/candidate.dart';
import 'package:sportify/features/swipe/data/swipe_repository.dart';

/// Stands in for [SwipeRepository] so tests never touch the network.
class FakeSwipeRepository implements SwipeRepository {
  FakeSwipeRepository({List<List<Candidate>>? batches}) : batches = batches ?? [];

  /// Each fetch takes the next batch; once they run out, a fetch returns nobody.
  final List<List<Candidate>> batches;

  /// Ids whose swipe answers "you matched".
  final matches = <String>{};

  /// Thrown by every fetch / swipe when set.
  Object? fetchError;
  Object? swipeError;

  /// When set, swipes wait for it (to look at the screen while a request is open).
  Completer<void>? hold;

  final fetchCalls = <({int limit, String? sport})>[];
  final swipeCalls = <({String id, SwipeChoice choice})>[];

  @override
  Future<List<Candidate>> fetchCandidates({int limit = 20, String? sport}) async {
    fetchCalls.add((limit: limit, sport: sport));
    if (fetchError != null) throw fetchError!;
    return batches.isEmpty ? <Candidate>[] : batches.removeAt(0);
  }

  @override
  Future<bool> swipe(String targetId, SwipeChoice choice) async {
    swipeCalls.add((id: targetId, choice: choice));
    await hold?.future;
    if (swipeError != null) throw swipeError!;
    return matches.contains(targetId);
  }
}
