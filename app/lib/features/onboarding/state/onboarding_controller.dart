import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/data/models.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/data/profile_rules.dart';
import '../../profile/state/profile_providers.dart';

/// Where the user is in the four onboarding steps and what they chose so far.
class OnboardingState {
  const OnboardingState({
    this.step = 0,
    this.picks = const [],
    this.goals = const {},
    this.busy = false,
    this.message,
  });

  /// 0 sports, 1 levels, 2 goals, 3 profile.
  final int step;
  final List<SportPick> picks;
  final Set<PlayGoal> goals;
  final bool busy;

  /// What to tell the user about the current step (an error or a hint).
  final String? message;

  /// Every change clears [message] unless a new one is given.
  OnboardingState copyWith({int? step, List<SportPick>? picks, Set<PlayGoal>? goals, bool? busy, String? message}) =>
      OnboardingState(
        step: step ?? this.step,
        picks: picks ?? this.picks,
        goals: goals ?? this.goals,
        busy: busy ?? this.busy,
        message: message,
      );
}

class OnboardingController extends Notifier<OnboardingState> {
  static const maxSports = 3;

  @override
  OnboardingState build() => const OnboardingState();

  void toggleSport(String slug) {
    final chosen = state.picks.any((p) => p.slug == slug);
    if (chosen) {
      state = state.copyWith(picks: state.picks.where((p) => p.slug != slug).toList());
    } else if (state.picks.length >= maxSports) {
      state = state.copyWith(message: 'Pick up to 3.');
    } else {
      state = state.copyWith(picks: [...state.picks, SportPick(slug, SkillLevel.beginner)]);
    }
  }

  void setLevel(String slug, SkillLevel level) => state = state.copyWith(
        picks: [for (final p in state.picks) p.slug == slug ? p.withLevel(level) : p],
      );

  void toggleGoal(PlayGoal goal) {
    final goals = {...state.goals};
    if (!goals.remove(goal)) goals.add(goal);
    state = state.copyWith(goals: goals);
  }

  /// Moves from the sports, levels or goals step to the next one.
  void next() {
    switch (state.step) {
      case 0 when state.picks.isEmpty:
        state = state.copyWith(message: 'Choose at least 1 sport.');
      case 2 when state.goals.isEmpty:
        state = state.copyWith(message: 'Please choose at least one goal.');
      case < 3:
        state = state.copyWith(step: state.step + 1);
    }
  }

  void back() {
    if (state.step > 0) state = state.copyWith(step: state.step - 1);
  }

  /// Validates the profile fields, then creates everything in one request.
  /// On success it reloads the profile, which moves the app past onboarding.
  Future<void> finish({required String displayName, required String username, required String bio}) async {
    final name = displayName.trim();
    final uname = username.trim().toLowerCase();
    final cleanBio = bio.trim();

    final invalid = displayNameError(name) ?? usernameError(uname) ?? bioError(cleanBio);
    if (invalid != null) {
      state = state.copyWith(message: invalid);
      return;
    }

    state = state.copyWith(busy: true);
    final repo = ref.read(profileRepositoryProvider);
    try {
      if (await repo.isUsernameTaken(uname)) {
        state = state.copyWith(busy: false, message: 'That username is taken.');
        return;
      }
      await repo.completeOnboarding(
        username: uname,
        displayName: name,
        bio: cleanBio.isEmpty ? null : cleanBio,
        picks: state.picks,
        goals: state.goals,
      );
      ref.invalidate(myProfileProvider);
    } on ProfileFailure catch (failure) {
      switch (failure.kind) {
        // Done already (for example a double tap): just move on.
        case ProfileFailureKind.alreadyOnboarded:
          ref.invalidate(myProfileProvider);
        case ProfileFailureKind.invalidSports:
          state = state.copyWith(busy: false, step: 0, message: failure.message);
        case ProfileFailureKind.noGoals:
          state = state.copyWith(busy: false, step: 2, message: failure.message);
        default:
          state = state.copyWith(busy: false, message: failure.message);
      }
    } catch (_) {
      state = state.copyWith(busy: false, message: 'Could not connect. Check your connection and try again.');
    }
  }
}

/// Auto-disposed, so a new user never sees the previous user's choices.
final onboardingControllerProvider =
    NotifierProvider.autoDispose<OnboardingController, OnboardingState>(OnboardingController.new);
