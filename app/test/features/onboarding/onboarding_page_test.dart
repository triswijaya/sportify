import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/onboarding/ui/onboarding_page.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';
import 'package:sportify/features/profile/state/profile_providers.dart';

import '../../support/fake_profile_repository.dart';

void main() {
  late FakeProfileRepository repo;

  setUp(() => repo = FakeProfileRepository());

  Future<void> pumpPage(WidgetTester tester) async {
    // Tall enough that every card is on screen, so taps need no scrolling.
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          profileRepositoryProvider.overrideWithValue(repo),
          myProfileProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(home: OnboardingPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  final next = find.byKey(const Key('continue'));

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pump();
  }

  Future<void> goNext(WidgetTester tester) async {
    await tester.tap(next);
    await tester.pumpAndSettle();
  }

  // After a successful finish the page waits to be replaced by the app (the
  // button keeps spinning), so there is nothing to settle; pump a few frames.
  Future<void> finish(WidgetTester tester) async {
    await tester.tap(next);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('starts on the sports step with every active sport', (tester) async {
    await pumpPage(tester);

    expect(find.text('What do you want to play?'), findsOneWidget);
    expect(find.text('Pick up to 3'), findsOneWidget);
    for (final s in FakeProfileRepository.defaultSports) {
      expect(find.text(s.name), findsOneWidget);
    }
  });

  testWidgets('Next with no sport chosen shows a message and stays', (tester) async {
    await pumpPage(tester);
    await goNext(tester);

    expect(find.text('Choose at least 1 sport.'), findsOneWidget);
    expect(find.text('What do you want to play?'), findsOneWidget);
  });

  testWidgets('a fourth sport is refused', (tester) async {
    await pumpPage(tester);
    for (final slug in ['badminton', 'football', 'running', 'tennis']) {
      await tapKey(tester, 'sport-$slug');
    }

    expect(find.text('Pick up to 3.'), findsOneWidget);
  });

  testWidgets('the level step lists the chosen sports with the three level cards', (tester) async {
    await pumpPage(tester);
    await tapKey(tester, 'sport-badminton');
    await tapKey(tester, 'sport-running');
    await goNext(tester);

    expect(find.text('How would you describe yourself?'), findsOneWidget);
    expect(find.text('BADMINTON'), findsOneWidget);
    expect(find.text('RUNNING'), findsOneWidget);
    expect(find.text('Competitive'), findsNWidgets(2));
    expect(find.text('Play for fun'), findsNWidgets(2));
  });

  testWidgets('Back returns to the previous step and keeps the choices', (tester) async {
    await pumpPage(tester);
    await tapKey(tester, 'sport-badminton');
    await goNext(tester);

    await tester.tap(find.byKey(const Key('back')));
    await tester.pumpAndSettle();

    expect(find.text('What do you want to play?'), findsOneWidget);
    expect(
      find.descendant(of: find.byKey(const Key('sport-badminton')), matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
  });

  testWidgets('the goals step needs at least one goal', (tester) async {
    await pumpPage(tester);
    await tapKey(tester, 'sport-badminton');
    await goNext(tester);
    await goNext(tester);

    expect(find.text("What's your goal right now?"), findsOneWidget);
    await goNext(tester);
    expect(find.text('Please choose at least one goal.'), findsOneWidget);
  });

  testWidgets('completing all four steps sends everything the user chose', (tester) async {
    await pumpPage(tester);

    await tapKey(tester, 'sport-badminton');
    await tapKey(tester, 'sport-running');
    await goNext(tester);

    await tapKey(tester, 'level-badminton-advanced');
    await goNext(tester);

    await tapKey(tester, 'goal-host_games');
    await tapKey(tester, 'goal-get_fitter');
    await goNext(tester);

    expect(find.text('Complete your profile'), findsOneWidget);
    expect(find.text('Finish Setup'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('displayName')), 'Tris');
    await tester.enterText(find.byKey(const Key('username')), 'Tris_W');
    await tester.enterText(find.byKey(const Key('bio')), 'Main badminton tiap Sabtu');
    await finish(tester);

    final call = repo.onboardingCalls.single;
    expect(call.username, 'tris_w');
    expect(call.displayName, 'Tris');
    expect(call.bio, 'Main badminton tiap Sabtu');
    expect(call.picks.map((p) => (p.slug, p.level)), [
      ('badminton', SkillLevel.advanced),
      ('running', SkillLevel.beginner),
    ]);
    expect(call.goals, {PlayGoal.hostGames, PlayGoal.getFitter});
  });

  testWidgets('a taken username is shown on the profile step', (tester) async {
    repo.takenUsernames.add('tris');
    await pumpPage(tester);
    await tapKey(tester, 'sport-badminton');
    await goNext(tester);
    await goNext(tester);
    await tapKey(tester, 'goal-host_games');
    await goNext(tester);

    await tester.enterText(find.byKey(const Key('displayName')), 'Tris');
    await tester.enterText(find.byKey(const Key('username')), 'tris');
    await goNext(tester);

    expect(find.text('That username is taken.'), findsOneWidget);
    expect(repo.onboardingCalls, isEmpty);
  });

  testWidgets('the username is checked while typing', (tester) async {
    repo.takenUsernames.add('tris');
    await pumpPage(tester);
    await tapKey(tester, 'sport-badminton');
    await goNext(tester);
    await goNext(tester);
    await tapKey(tester, 'goal-host_games');
    await goNext(tester);

    final status = find.byKey(const Key('usernameStatus'));
    await tester.enterText(find.byKey(const Key('username')), 'ab');
    await tester.pump();
    expect(tester.widget<Text>(status).data, contains('3 to 30'));

    await tester.enterText(find.byKey(const Key('username')), 'tris');
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<Text>(status).data, 'That username is taken.');

    await tester.enterText(find.byKey(const Key('username')), 'budi');
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<Text>(status).data, 'Available');
    expect(repo.onboardingCalls, isEmpty);
  });

  testWidgets('a failed request shows the reason and keeps the form', (tester) async {
    repo.onboardingError = StateError('offline');
    await pumpPage(tester);
    await tapKey(tester, 'sport-badminton');
    await goNext(tester);
    await goNext(tester);
    await tapKey(tester, 'goal-host_games');
    await goNext(tester);

    await tester.enterText(find.byKey(const Key('displayName')), 'Tris');
    await tester.enterText(find.byKey(const Key('username')), 'tris');
    await goNext(tester);

    expect(find.textContaining('connect'), findsOneWidget);
    expect(find.text('Tris'), findsOneWidget);
  });
}
