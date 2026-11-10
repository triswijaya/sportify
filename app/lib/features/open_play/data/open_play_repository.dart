import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import 'open_play.dart';

enum OpenPlayFailureKind { full, started, notFound, unknown }

/// A failure the UI can show as is: the message is already for the user.
class OpenPlayFailure implements Exception {
  const OpenPlayFailure(this.kind, this.message);

  final OpenPlayFailureKind kind;
  final String message;

  @override
  String toString() => 'OpenPlayFailure($kind)';
}

/// Maps the database error codes of `join_open_play` (see supabase/migrations/..._open_play.sql).
/// Unknown codes get a generic message on purpose: server text can reveal internals.
OpenPlayFailure openPlayFailureFrom(PostgrestException e) => switch (e.code) {
  'OP001' => const OpenPlayFailure(OpenPlayFailureKind.full, 'This game is full.'),
  'OP002' => const OpenPlayFailure(OpenPlayFailureKind.started, 'This game has already started.'),
  'OP003' => const OpenPlayFailure(OpenPlayFailureKind.notFound, 'This game is no longer available.'),
  _ => const OpenPlayFailure(OpenPlayFailureKind.unknown, "Couldn't join. Check your connection."),
};

/// The only place that reads open plays and joins them.
class OpenPlayRepository {
  const OpenPlayRepository(this._client);

  final SupabaseClient _client;

  /// Games that have not started, soonest first. [sport] keeps one sport.
  Future<List<OpenPlay>> fetchUpcoming({String? sport}) async {
    final rows = await _client.rpc('open_plays_upcoming', params: {'p_sport': sport});
    return [for (final row in rows as List<dynamic>) OpenPlay.fromJson(row as Map<String, dynamic>)];
  }

  /// Takes a slot. Joining a game I am already in succeeds without changes, so repeating
  /// the call is safe. The database decides whether there is room.
  Future<void> join(String id) async {
    try {
      await _client.rpc('join_open_play', params: {'p_open_play_id': id});
    } on PostgrestException catch (e) {
      throw openPlayFailureFrom(e);
    }
  }
}

final openPlayRepositoryProvider = Provider<OpenPlayRepository>(
  (ref) => OpenPlayRepository(ref.watch(supabaseClientProvider)),
);
