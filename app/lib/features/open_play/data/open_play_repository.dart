import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import 'open_play.dart';

enum OpenPlayFailureKind { full, started, notFound, host, notHost, invalid, unknown }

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

/// Maps the database error codes of `leave_open_play`.
OpenPlayFailure leaveFailureFrom(PostgrestException e) => switch (e.code) {
  'OP002' => const OpenPlayFailure(OpenPlayFailureKind.started, 'This game has already started.'),
  'OP003' => const OpenPlayFailure(OpenPlayFailureKind.notFound, 'This game is no longer available.'),
  'OP004' => const OpenPlayFailure(OpenPlayFailureKind.host, "You're hosting this game, so you can't leave it."),
  _ => const OpenPlayFailure(OpenPlayFailureKind.unknown, "Couldn't leave. Check your connection."),
};

/// Maps the database error codes of `update_open_play`. 23514 is a column check (lengths, 2 to
/// 100 players), as when creating.
OpenPlayFailure updateFailureFrom(PostgrestException e) => switch (e.code) {
  'OP002' => const OpenPlayFailure(OpenPlayFailureKind.started, 'This game has already started.'),
  'OP003' => const OpenPlayFailure(OpenPlayFailureKind.notFound, 'This game is no longer available.'),
  'OP005' => const OpenPlayFailure(OpenPlayFailureKind.notHost, 'Only the host can change this game.'),
  'OP006' => const OpenPlayFailure(OpenPlayFailureKind.invalid, 'More players have already joined than that.'),
  'OP007' => const OpenPlayFailure(OpenPlayFailureKind.invalid, 'The start time must be in the future.'),
  '23514' => const OpenPlayFailure(OpenPlayFailureKind.invalid, 'Check the title, venue and number of players.'),
  _ => const OpenPlayFailure(OpenPlayFailureKind.unknown, "Couldn't save the changes. Check your connection."),
};

/// Maps the database error codes of `cancel_open_play`.
OpenPlayFailure cancelFailureFrom(PostgrestException e) => switch (e.code) {
  'OP002' => const OpenPlayFailure(OpenPlayFailureKind.started, 'This game has already started.'),
  'OP003' => const OpenPlayFailure(OpenPlayFailureKind.notFound, 'This game is no longer available.'),
  'OP005' => const OpenPlayFailure(OpenPlayFailureKind.notHost, 'Only the host can cancel this game.'),
  _ => const OpenPlayFailure(OpenPlayFailureKind.unknown, "Couldn't cancel the game. Check your connection."),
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

  /// Games that have not started, soonest first. [sport] keeps one sport; [mine] keeps the games I am in.
  /// The server answers with at most 50, after both have narrowed the list.
  Future<List<OpenPlay>> fetchUpcoming({String? sport, bool mine = false}) async {
    final rows = await _client.rpc('open_plays_upcoming', params: {'p_sport': sport, 'p_mine': mine});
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

  /// Changes my game. The sport stays. The database refuses a start in the past, a capacity
  /// below the players already in, and anyone but the host.
  Future<void> update(
    String id, {
    required String title,
    required DateTime startsAt,
    required String venue,
    required int maxPlayers,
  }) async {
    try {
      await _client.rpc(
        'update_open_play',
        params: {
          'p_open_play_id': id,
          'p_title': title,
          'p_starts_at': startsAt.toUtc().toIso8601String(),
          'p_venue_name': venue,
          'p_max_players': maxPlayers,
        },
      );
    } on PostgrestException catch (e) {
      throw updateFailureFrom(e);
    }
  }

  /// Removes my game and its players. Only the host can, and only before it starts.
  Future<void> cancel(String id) async {
    try {
      await _client.rpc('cancel_open_play', params: {'p_open_play_id': id});
    } on PostgrestException catch (e) {
      throw cancelFailureFrom(e);
    }
  }

  /// Everyone in a game, the host first (the host joins when the game is created).
  Future<List<Participant>> fetchParticipants(String id) async {
    final rows = await _client
        .from('open_play_participants')
        .select('joined_at, profiles(id, username, display_name)')
        .eq('open_play_id', id)
        .order('joined_at', ascending: true);
    return [for (final row in rows) Participant.fromJson(row)];
  }

  /// Gives up my slot. Leaving a game I am not in succeeds without changes, so repeating
  /// the call is safe.
  Future<void> leave(String id) async {
    try {
      await _client.rpc('leave_open_play', params: {'p_open_play_id': id});
    } on PostgrestException catch (e) {
      throw leaveFailureFrom(e);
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
