import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import 'open_play.dart';

enum OpenPlayFailureKind { full, started, notFound, invalid, unknown }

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

/// Maps the errors of inserting an open play. 42501 is the row policy (the start must be
/// ahead of the server clock), 23514 a column check (lengths, 2 to 100 players).
OpenPlayFailure createFailureFrom(PostgrestException e) => switch (e.code) {
  '42501' => const OpenPlayFailure(OpenPlayFailureKind.invalid, 'The start time must be in the future.'),
  '23514' => const OpenPlayFailure(OpenPlayFailureKind.invalid, 'Check the title, venue and number of players.'),
  _ => const OpenPlayFailure(OpenPlayFailureKind.unknown, "Couldn't create the game. Check your connection."),
};

/// The only place that reads open plays, creates them and joins them.
class OpenPlayRepository {
  const OpenPlayRepository(this._client);

  final SupabaseClient _client;

  /// Games that have not started, soonest first. [sport] keeps one sport.
  Future<List<OpenPlay>> fetchUpcoming({String? sport}) async {
    final rows = await _client.rpc('open_plays_upcoming', params: {'p_sport': sport});
    return [for (final row in rows as List<dynamic>) OpenPlay.fromJson(row as Map<String, dynamic>)];
  }

  /// Hosts a game. The host is not sent: the database fills it in from the signed-in user
  /// and puts the host in the first slot.
  Future<void> create({
    required String sport,
    required String title,
    required DateTime startsAt,
    required String venue,
    required int maxPlayers,
  }) async {
    try {
      await _client.from('open_plays').insert({
        'sport_slug': sport,
        'title': title,
        'starts_at': startsAt.toUtc().toIso8601String(),
        'venue_name': venue,
        'max_players': maxPlayers,
      });
    } on PostgrestException catch (e) {
      throw createFailureFrom(e);
    }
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
