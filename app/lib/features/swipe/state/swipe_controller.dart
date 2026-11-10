import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/candidate.dart';
import '../data/swipe_repository.dart';

const _keep = Object();

class SwipeState {
  const SwipeState({
    this.deck = const [],
    this.loading = true,
    this.exhausted = false,
    this.error,
    this.message,
    this.match,
    this.sport,
  });

  /// The cards still to swipe; the first one is on top.
  final List<Candidate> deck;

  /// A load is running.
  final bool loading;

  /// The last load found nobody new.
  final bool exhausted;

  /// Set when a load failed.
  final String? error;

  /// A notice about something that just happened (a swipe that was undone).
  final String? message;

  /// Set when a like turned into a match, until the match screen is dismissed.
  final Candidate? match;

  /// Slug of the sport filter, or null for everyone.
  final String? sport;

  /// For `error`, `message`, `match` and `sport`, leaving the argument out keeps the
  /// current value and passing null clears it.
  SwipeState copyWith({
    List<Candidate>? deck,
    bool? loading,
    bool? exhausted,
    Object? error = _keep,
    Object? message = _keep,
    Object? match = _keep,
    Object? sport = _keep,
  }) =>
      SwipeState(
        deck: deck ?? this.deck,
        loading: loading ?? this.loading,
        exhausted: exhausted ?? this.exhausted,
        error: identical(error, _keep) ? this.error : error as String?,
        message: identical(message, _keep) ? this.message : message as String?,
        match: identical(match, _keep) ? this.match : match as Candidate?,
        sport: identical(sport, _keep) ? this.sport : sport as String?,
      );
}

/// The swipe deck. A swipe takes the card off the screen at once and is sent in the
/// background; if the server refuses, the card comes back (see [swipeTop]).
class SwipeController extends Notifier<SwipeState> {
  /// Ask for more when fewer cards than this are left.
  static const refillBelow = 5;

  final _inFlight = <String>{};
  var _generation = 0;
  var _fetching = false;

  @override
  SwipeState build() {
    Future.microtask(_fetch);
    return const SwipeState();
  }

  SwipeRepository get _repo => ref.read(swipeRepositoryProvider);

  /// Loads more people. A newer load (a changed filter, a refresh) makes an older
  /// one that is still running irrelevant, so its answer is dropped.
  Future<void> _fetch({bool force = false}) async {
    if (_fetching && !force) return;
    final generation = ++_generation;
    _fetching = true;
    state = state.copyWith(loading: true, error: null);
    try {
      final people = await _repo.fetchCandidates(sport: state.sport);
      if (!ref.mounted || generation != _generation) return;
      // Skip people already in the deck or whose swipe is still on its way: the
      // server does not know about those swipes yet, so it may list them again.
      final known = {...state.deck.map((c) => c.id), ..._inFlight};
      final fresh = people.where((c) => !known.contains(c.id)).toList();
      state = state.copyWith(deck: [...state.deck, ...fresh], loading: false, exhausted: fresh.isEmpty);
    } catch (_) {
      if (!ref.mounted || generation != _generation) return;
      state = state.copyWith(loading: false, error: 'Could not load people. Check your connection.');
    } finally {
      if (generation == _generation) _fetching = false;
    }
  }

  /// Try again after an error, or look for new people once the deck ran out.
  Future<void> reload() {
    state = state.copyWith(exhausted: false, error: null);
    return _fetch(force: true);
  }

  /// Show only people who play [slug], or everyone when null.
  Future<void> setSport(String? slug) {
    state = state.copyWith(deck: const [], sport: slug, exhausted: false, error: null);
    return _fetch(force: true);
  }

  /// Swipes the top card. The card leaves the deck before the server answers
  /// (optimistic); if the request fails it returns on top with a message.
  Future<void> swipeTop(SwipeChoice choice) async {
    if (state.deck.isEmpty) return;
    final person = state.deck.first;
    _inFlight.add(person.id);
    state = state.copyWith(deck: state.deck.sublist(1), message: null);
    if (state.deck.length < refillBelow && !state.exhausted) unawaited(_fetch());

    try {
      final matched = await _repo.swipe(person.id, choice);
      if (!ref.mounted) return;
      // A pass can come back "matched" for someone you already match with; only a like is news.
      if (matched && choice == SwipeChoice.like) state = state.copyWith(match: person);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        deck: [person, ...state.deck],
        exhausted: false,
        message: "Couldn't save your swipe. Try again.",
      );
    } finally {
      _inFlight.remove(person.id);
    }
  }

  void dismissMatch() => state = state.copyWith(match: null);
}

/// Auto-disposed, so a different user never sees the previous user's deck.
final swipeControllerProvider = NotifierProvider.autoDispose<SwipeController, SwipeState>(SwipeController.new);
