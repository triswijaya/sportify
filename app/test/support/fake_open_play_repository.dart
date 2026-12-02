import 'dart:async';

import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';

/// Stands in for [OpenPlayRepository] so tests never touch the network. Joining
/// updates `games` the way the server would, so a refresh shows the new truth.
class FakeOpenPlayRepository implements OpenPlayRepository {
  FakeOpenPlayRepository({List<OpenPlay>? games}) : games = games ?? [];

  List<OpenPlay> games;

  /// How many games a list answers with, as the server's limit does. The server filters before it limits.
  int listLimit = 50;

  /// Whether each fetchUpcoming asked for only my games.
  final fetchMine = <bool>[];

  /// Thrown by the matching call when set.
  Object? fetchError;
  Object? joinError;

  /// When set, joins wait for it (to look at the screen while a request is open).
  Completer<void>? hold;

  /// When set, fetches wait for it (to answer later than a join).
  Completer<void>? fetchHold;

  /// Thrown by [create] when set.
  Object? createError;

  /// Thrown by [update] and [cancel] when set.
  Object? manageError;

  /// Thrown by [leave] and [fetchParticipants] when set.
  Object? leaveError;
  Object? participantsError;

  /// Who is in each game, by game id, for [fetchParticipants].
  final participants = <String, List<Participant>>{};

  final fetchCalls = <String?>[];
  final joinCalls = <String>[];
  final leaveCalls = <String>[];
  final cancelCalls = <String>[];
  final updateCalls = <({String id, String title, DateTime startsAt, String venue, int maxPlayers})>[];
  final participantsCalls = <String>[];
  final createCalls = <({String sport, String title, DateTime startsAt, String venue, int maxPlayers})>[];

  @override
  Future<void> create({
    required String sport,
    required String title,
    required DateTime startsAt,
    required String venue,
    required int maxPlayers,
  }) async {
    createCalls.add((sport: sport, title: title, startsAt: startsAt, venue: venue, maxPlayers: maxPlayers));
    await hold?.future;
    if (createError != null) throw createError!;
    // The server adds the host as the first player and counts them as joined.
    games = [
      ...games,
      game(
        'new-${createCalls.length}',
        title: title,
        sportSlug: sport,
        sportName: sport,
        players: 1,
        maxPlayers: maxPlayers,
        joined: true,
        startsAt: startsAt,
      ),
    ];
  }

  @override
  Future<List<OpenPlay>> fetchUpcoming({String? sport, bool mine = false}) async {
    fetchCalls.add(sport);
    fetchMine.add(mine);
    // The answer is what the server held when the request was made, as in real life: narrowed by sport and
    // by membership first, then cut to the limit.
    final snapshot = [
      for (final g in games)
        if ((sport == null || g.sportSlug == sport) && (!mine || g.joined)) g,
    ].take(listLimit).toList();
    await fetchHold?.future;
    if (fetchError != null) throw fetchError!;
    return snapshot;
  }

  @override
  Future<List<Participant>> fetchParticipants(String id) async {
    participantsCalls.add(id);
    await hold?.future;
    if (participantsError != null) throw participantsError!;
    return participants[id] ?? const [];
  }

  @override
  Future<void> update(
    String id, {
    required String title,
    required DateTime startsAt,
    required String venue,
    required int maxPlayers,
  }) async {
    updateCalls.add((id: id, title: title, startsAt: startsAt, venue: venue, maxPlayers: maxPlayers));
    await hold?.future;
    if (manageError != null) throw manageError!;
    games = [
      for (final g in games)
        if (g.id == id) g.copyWith(title: title, startsAt: startsAt, venueName: venue, maxPlayers: maxPlayers) else g,
    ];
  }

  @override
  Future<void> cancel(String id) async {
    cancelCalls.add(id);
    await hold?.future;
    if (manageError != null) throw manageError!;
    games = [
      for (final g in games)
        if (g.id != id) g,
    ];
  }

  @override
  Future<void> leave(String id) async {
    leaveCalls.add(id);
    await hold?.future;
    if (leaveError != null) throw leaveError!;
    games = [
      for (final g in games)
        if (g.id == id && g.joined) g.copyWith(players: g.players - 1, joined: false) else g,
    ];
  }

  @override
  Future<void> join(String id) async {
    joinCalls.add(id);
    await hold?.future;
    if (joinError != null) throw joinError!;
    games = [
      for (final g in games)
        if (g.id == id && !g.joined) g.copyWith(players: g.players + 1, joined: true) else g,
    ];
  }
}

/// A game 2 days from now that nobody but the host has joined.
OpenPlay game(
  String id, {
  String hostId = 'host-1',
  String title = 'Evening doubles',
  String sportSlug = 'badminton',
  String sportName = 'Badminton',
  int players = 1,
  int maxPlayers = 4,
  bool joined = false,
  DateTime? startsAt,
}) => OpenPlay(
  id: id,
  hostId: hostId,
  hostName: 'Rani',
  sportSlug: sportSlug,
  sportName: sportName,
  title: title,
  startsAt: // Far ahead, so the edit form (which refuses a start in the past) accepts it whatever day the tests run.
      startsAt ?? DateTime.utc(2099, 11, 14, 11),
  venueName: 'GOR Senayan',
  maxPlayers: maxPlayers,
  players: players,
  joined: joined,
);
