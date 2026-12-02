import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/open_play.dart';
import '../data/open_play_repository.dart';

const _keep = Object();

class OpenPlayState {
  const OpenPlayState({
    this.games = const [],
    this.loading = true,
    this.error,
    this.message,
    this.sport,
    this.filter = GameFilter.all,
    this.query = '',
  });

  /// Upcoming games, soonest first.
  final List<OpenPlay> games;
  final bool loading;

  /// Set when a load failed.
  final String? error;

  /// A notice about something that just happened (a join that was refused).
  final String? message;

  /// Slug of the sport filter, or null for every sport.
  final String? sport;

  /// The chip and the search text. They narrow [games] on the phone; see [visible].
  final GameFilter filter;
  final String query;

  // shortcut: Open, Full and Today narrow only the 50 games the server returns (the nearest ones), so a game that
  // is full or open further off is not shown under them; page the list if that matters. My Games is asked of the
  // server, so none of mine is missing.
  /// What the list shows: [games] that pass the chip and the search.
  List<OpenPlay> visible(DateTime now) => [
    for (final g in games)
      if (filter.matches(g, now) && g.matchesSearch(query)) g,
  ];

  /// For `error`, `message` and `sport`, leaving the argument out keeps the current
  /// value and passing null clears it.
  OpenPlayState copyWith({
    List<OpenPlay>? games,
    bool? loading,
    Object? error = _keep,
    Object? message = _keep,
    Object? sport = _keep,
    GameFilter? filter,
    String? query,
  }) => OpenPlayState(
    games: games ?? this.games,
    loading: loading ?? this.loading,
    error: identical(error, _keep) ? this.error : error as String?,
    message: identical(message, _keep) ? this.message : message as String?,
    sport: identical(sport, _keep) ? this.sport : sport as String?,
    filter: filter ?? this.filter,
    query: query ?? this.query,
  );
}

/// The Open Play list. Joining shows me in the game at once and asks the server in the
/// background; the server decides whether there was room, and its answer wins.
class OpenPlayController extends Notifier<OpenPlayState> {
  final _inFlight = <String>{};
  var _generation = 0;

  OpenPlayRepository get _repo => ref.read(openPlayRepositoryProvider);

  @override
  OpenPlayState build() {
    Future.microtask(_fetch);
    return const OpenPlayState();
  }

  /// Loads the list. A newer load, or a join, makes one that is still running out of
  /// date, so its answer is dropped.
  Future<void> _fetch() async {
    final generation = ++_generation;
    try {
      final fetched = await _repo.fetchUpcoming(sport: state.sport, mine: state.filter == GameFilter.mine);
      if (!ref.mounted || generation != _generation) return;
      // A game I am joining right now keeps its local look: the server has not committed it yet.
      final local = {for (final g in state.games) g.id: g};
      state = state.copyWith(
        games: [for (final g in fetched) _inFlight.contains(g.id) ? local[g.id] ?? g : g],
        loading: false,
        error: null,
      );
    } catch (_) {
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(loading: false, error: 'Could not load games. Check your connection.');
    }
  }

  /// Try again after an error, or look for new games.
  Future<void> reload() {
    state = state.copyWith(error: null, loading: state.games.isEmpty);
    return _fetch();
  }

  /// Show one sport, or every sport when null.
  Future<void> setSport(String? slug) {
    state = state.copyWith(games: const [], sport: slug, error: null, loading: true);
    return _fetch();
  }

  /// Hosts a game and refreshes the list. Returns null on success, otherwise the text to
  /// show on the form. The caller stops a second press while this runs.
  Future<String?> create({
    required String sport,
    required String title,
    required DateTime startsAt,
    required String venue,
    required int maxPlayers,
  }) async {
    try {
      await _repo.create(sport: sport, title: title, startsAt: startsAt, venue: venue, maxPlayers: maxPlayers);
    } on OpenPlayFailure catch (failure) {
      return failure.message;
    } catch (_) {
      return "Couldn't create the game. Check your connection.";
    }
    if (ref.mounted) await _fetch();
    return null;
  }

  /// Changes my game and refreshes the list. Returns null on success, otherwise the text to
  /// show on the form.
  Future<String?> update(
    String id, {
    required String title,
    required DateTime startsAt,
    required String venue,
    required int maxPlayers,
  }) async {
    try {
      await _repo.update(id, title: title, startsAt: startsAt, venue: venue, maxPlayers: maxPlayers);
    } on OpenPlayFailure catch (failure) {
      return failure.message;
    } catch (_) {
      return "Couldn't save the changes. Check your connection.";
    }
    if (ref.mounted) await _fetch();
    return null;
  }

  /// Cancels my game and refreshes the list. Returns null on success, otherwise the text to show.
  /// Nothing is hidden before the server agrees: a cancelled game cannot be brought back.
  Future<String?> cancel(String id) async {
    try {
      await _repo.cancel(id);
    } on OpenPlayFailure catch (failure) {
      return failure.message;
    } catch (_) {
      return "Couldn't cancel the game. Check your connection.";
    }
    if (ref.mounted) await _fetch();
    return null;
  }

  /// Picks a chip. Going to or from My Games loads the list again, because the server does that filtering;
  /// the other chips narrow what is already on the phone.
  Future<void> setFilter(GameFilter filter) {
    final reload = (filter == GameFilter.mine) != (state.filter == GameFilter.mine);
    if (!reload) {
      state = state.copyWith(filter: filter);
      return Future.value();
    }
    state = state.copyWith(filter: filter, games: const [], error: null, loading: true);
    return _fetch();
  }

  void setQuery(String query) => state = state.copyWith(query: query);

  /// Joins a game. Nothing is sent for a game I am already in, a full one, one that is
  /// not listed, or one whose join is still on its way.
  Future<void> join(String id) async {
    final before = _listed(id);
    if (before == null || before.joined || before.isFull) return;
    await _change(
      before,
      before.copyWith(players: before.players + 1, joined: true),
      _repo.join,
      "Couldn't join. Check your connection.",
    );
  }

  /// Leaves a game. Nothing is sent for a game I am not in, one that is not listed, or
  /// one whose join or leave is still on its way. The host is refused by the server.
  Future<void> leave(String id) async {
    final before = _listed(id);
    if (before == null || !before.joined) return;
    await _change(
      before,
      before.copyWith(players: before.players - 1, joined: false),
      _repo.leave,
      "Couldn't leave. Check your connection.",
    );
  }

  OpenPlay? _listed(String id) => state.games.where((g) => g.id == id).firstOrNull;

  /// Shows [after] at once and asks the server; its answer wins. [before] comes back if it refuses.
  Future<void> _change(
    OpenPlay before,
    OpenPlay after,
    Future<void> Function(String id) call,
    String connectionMessage,
  ) async {
    final id = before.id;
    if (_inFlight.contains(id)) return;

    _inFlight.add(id);
    _generation++; // a list that was requested before this change no longer shows the truth
    _replace(after);
    state = state.copyWith(message: null);

    try {
      await call(id);
      if (!ref.mounted) return;
      _inFlight.remove(id);
      // My own count is a guess: others may have joined or left too. Ask for the real one.
      unawaited(_fetch());
    } on OpenPlayFailure catch (failure) {
      if (!ref.mounted) return;
      _inFlight.remove(id);
      _replace(before);
      state = state.copyWith(message: failure.message);
      // Full, started or gone: the list was out of date, so show what is true now.
      if (failure.kind != OpenPlayFailureKind.unknown) unawaited(_fetch());
    } catch (_) {
      if (!ref.mounted) return;
      _inFlight.remove(id);
      _replace(before);
      state = state.copyWith(message: connectionMessage);
    }
  }

  void _replace(OpenPlay game) {
    state = state.copyWith(games: [for (final g in state.games) g.id == game.id ? game : g]);
  }
}

/// Auto-disposed, so a different user never sees the previous user's list.
final openPlayControllerProvider = NotifierProvider.autoDispose<OpenPlayController, OpenPlayState>(
  OpenPlayController.new,
);

/// Who is in a game, for its page. Reloaded by the page whenever the count changes.
final participantsProvider = FutureProvider.autoDispose.family<List<Participant>, String>(
  (ref, id) => ref.watch(openPlayRepositoryProvider).fetchParticipants(id),
  retry: (_, _) => null, // the page has its own "Try again"
);
