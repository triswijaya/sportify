import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/onboarding/state/onboarding_controller.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/fake_profile_repository.dart';

void main() {
  late FakeProfileRepository repo;
  late ProviderContainer container;
  late int profileLoads;

  setUp(() async {
    repo = FakeProfileRepository();
    profileLoads = 0;
    container = ProviderContainer(overrides: [
      profileRepositoryProvider.overrideWithValue(repo),
      myProfileProvider.overrideWith((ref) async {
        profileLoads++;
        return null;
      }),
    ]);
    addTearDown(container.dispose);
    // Keep both alive: the first so invalidating it reloads, the second because it auto-disposes.
    container.listen(myProfileProvider, (_, _) {});
    container.listen(onboardingControllerProvider, (_, _) {});
    await container.read(myProfileProvider.future);
  });

  OnboardingController controller() => container.read(onboardingControllerProvider.notifier);
  OnboardingState state() => container.read(onboardingControllerProvider);

  /// Walks to the last step with one sport and one goal chosen.
  void reachProfileStep() {
    controller()
      ..toggleSport('badminton')
      ..next() // sports -> levels
      ..next() // levels -> goals
      ..toggleGoal(PlayGoal.hostGames)
      ..next(); // goals -> profile
  }

  group('sports', () {
    test('a chosen sport starts at the beginner level', () {
      controller().toggleSport('badminton');
      expect(state().picks.map((p) => (p.slug, p.level)), [('badminton', SkillLevel.beginner)]);
    });

    test('choosing a chosen sport again removes it', () {
      controller()
        ..toggleSport('badminton')
        ..toggleSport('badminton');
      expect(state().picks, isEmpty);
    });

    test('at most three sports; the fourth is refused with a message', () {
      controller()
        ..toggleSport('badminton')
        ..toggleSport('football')
        ..toggleSport('running')
        ..toggleSport('tennis');
      expect(state().picks.map((p) => p.slug), ['badminton', 'football', 'running']);
      expect(state().message, 'Pick up to 3.');
    });

    test('a level change touches only that sport', () {
      controller()
        ..toggleSport('badminton')
        ..toggleSport('football')
        ..setLevel('football', SkillLevel.advanced);
      expect(state().picks.map((p) => p.level), [SkillLevel.beginner, SkillLevel.advanced]);
    });
  });

  group('steps', () {
    test('cannot leave the sports step with nothing chosen', () {
      controller().next();
      expect(state().step, 0);
      expect(state().message, 'Choose at least 1 sport.');
    });

    test('cannot leave the goals step with nothing chosen', () {
      controller()
        ..toggleSport('badminton')
        ..next()
        ..next()
        ..next();
      expect(state().step, 2);
      expect(state().message, 'Please choose at least one goal.');
    });

    test('moves forward through all four steps and back again', () {
      reachProfileStep();
      expect(state().step, 3);
      controller().back();
      expect(state().step, 2);
    });

    test('back never goes before the first step', () {
      controller().back();
      expect(state().step, 0);
    });

    test('a message clears on the next action', () {
      controller().next();
      expect(state().message, isNotNull);
      controller().toggleSport('badminton');
      expect(state().message, isNull);
    });
  });

  group('finish', () {
    test('refuses an invalid username without calling the server', () async {
      reachProfileStep();
      await controller().finish(displayName: 'Tris', username: 'ab', bio: '');
      expect(state().message, contains('3 to 30'));
      expect(repo.onboardingCalls, isEmpty);
    });

    test('refuses a blank display name', () async {
      reachProfileStep();
      await controller().finish(displayName: '   ', username: 'tris', bio: '');
      expect(state().message, contains('name'));
      expect(repo.onboardingCalls, isEmpty);
    });

    test('refuses a bio over 150 characters', () async {
      reachProfileStep();
      await controller().finish(displayName: 'Tris', username: 'tris', bio: 'x' * 151);
      expect(state().message, contains('150'));
      expect(repo.onboardingCalls, isEmpty);
    });

    test('sends trimmed values, a lowercased username and an empty bio as null', () async {
      reachProfileStep();
      await controller().finish(displayName: '  Tris  ', username: ' Tris_W ', bio: '  ');

      final call = repo.onboardingCalls.single;
      expect(call.displayName, 'Tris');
      expect(call.username, 'tris_w');
      expect(call.bio, isNull);
      expect(call.picks.map((p) => p.slug), ['badminton']);
      expect(call.goals, {PlayGoal.hostGames});
    });

    test('on success the profile is reloaded, which moves the app on', () async {
      reachProfileStep();
      expect(profileLoads, 1);
      await controller().finish(displayName: 'Tris', username: 'tris', bio: 'Hi');
      await container.read(myProfileProvider.future);
      expect(profileLoads, 2);
    });

    test('a taken username is reported before the request is sent', () async {
      repo.takenUsernames.add('tris');
      reachProfileStep();
      await controller().finish(displayName: 'Tris', username: 'tris', bio: '');

      expect(state().message, 'That username is taken.');
      expect(state().busy, isFalse);
      expect(repo.onboardingCalls, isEmpty);
    });

    test('a username taken in the meantime is reported from the server answer', () async {
      repo.onboardingError = const ProfileFailure(ProfileFailureKind.usernameTaken, 'That username is taken.');
      reachProfileStep();
      await controller().finish(displayName: 'Tris', username: 'tris', bio: '');

      expect(state().message, 'That username is taken.');
      expect(state().step, 3);
    });

    test('invalid sports send the user back to the sports step', () async {
      repo.onboardingError = const ProfileFailure(ProfileFailureKind.invalidSports, 'Pick 1 to 3 different sports.');
      reachProfileStep();
      await controller().finish(displayName: 'Tris', username: 'tris', bio: '');

      expect(state().step, 0);
      expect(state().message, 'Pick 1 to 3 different sports.');
    });

    test('"already onboarded" counts as done and reloads the profile', () async {
      repo.onboardingError = const ProfileFailure(ProfileFailureKind.alreadyOnboarded, 'x');
      reachProfileStep();
      await controller().finish(displayName: 'Tris', username: 'tris', bio: '');
      await container.read(myProfileProvider.future);

      expect(profileLoads, 2);
    });

    test('an unexpected error shows a connection message and stops loading', () async {
      repo.onboardingError = StateError('socket closed');
      reachProfileStep();
      await controller().finish(displayName: 'Tris', username: 'tris', bio: '');

      expect(state().message, contains('connect'));
      expect(state().busy, isFalse);
    });
  });

  group('profileFailureFrom', () {
    ProfileFailureKind kind(String code) => profileFailureFrom(PostgrestException(message: 'x', code: code)).kind;

    test('maps the database error codes', () {
      expect(kind('ON001'), ProfileFailureKind.alreadyOnboarded);
      expect(kind('ON002'), ProfileFailureKind.invalidSports);
      expect(kind('ON003'), ProfileFailureKind.noGoals);
      expect(kind('23505'), ProfileFailureKind.usernameTaken);
      expect(kind('23514'), ProfileFailureKind.invalidProfile);
    });

    test('unknown codes never show server text', () {
      final failure = profileFailureFrom(const PostgrestException(message: 'internal detail', code: 'XX000'));
      expect(failure.kind, ProfileFailureKind.unknown);
      expect(failure.message, isNot(contains('internal')));
    });
  });
}
