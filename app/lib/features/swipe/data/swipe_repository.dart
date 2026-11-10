import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import 'candidate.dart';

/// The only place that reads the swipe deck and records swipes.
class SwipeRepository {
  const SwipeRepository(this._client);

  final SupabaseClient _client;

  /// People the caller has not swiped on yet, best fit first. [sport] keeps only
  /// people who play it.
  Future<List<Candidate>> fetchCandidates({int limit = 20, String? sport}) async {
    final rows = await _client.rpc('swipe_candidates', params: {'p_limit': limit, 'p_sport': sport});
    return [for (final row in rows as List<dynamic>) Candidate.fromJson(row as Map<String, dynamic>)];
  }

  /// Records the decision. True when the two of you now match. The first decision
  /// on a person is final, so repeating a swipe is safe.
  Future<bool> swipe(String targetId, SwipeChoice choice) async {
    final matched = await _client.rpc('swipe', params: {'p_target_id': targetId, 'p_choice': choice.name});
    return matched as bool;
  }
}

final swipeRepositoryProvider = Provider<SwipeRepository>(
  (ref) => SwipeRepository(ref.watch(supabaseClientProvider)),
);
