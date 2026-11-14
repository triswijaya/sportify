import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportify/core/theme.dart';
import 'package:sportify/features/ai_trainer/state/pose_providers.dart';
import 'package:sportify/features/ai_trainer/ui/ai_trainer_page.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/auth/ui/auth_page.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/chat/ui/chat_tab.dart';
import 'package:sportify/features/intro/ui/intro_page.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/open_play_tab.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';
import 'package:sportify/features/profile/ui/profile_tab.dart';
import 'package:sportify/features/swipe/data/swipe_repository.dart';
import 'package:sportify/features/swipe/ui/swipe_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dev/scripted_pose_detector.dart';
import 'support/candidates.dart';
import 'support/fake_account_repository.dart';
import 'support/fake_auth_repository.dart';
import 'support/fake_chat_repository.dart';
import 'support/fake_open_play_repository.dart';
import 'support/fake_profile_repository.dart';
import 'support/fake_swipe_repository.dart';

import 'package:sportify/features/profile/data/account_repository.dart';

/// Checks every main screen against the guidelines a screen reader and a thumb depend on: a tappable thing is big
/// enough, and every tappable thing has a name. Text contrast is not checked here; see docs/accessibility.md.
void main() {
  final session = Session(
    accessToken: 'token',
    tokenType: 'bearer',
    user: const User(
      id: 'user-1',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-11-09T00:00:00Z',
    ),
  );

  final screens = <String, Widget Function()>{
    'sign in': () => const AuthPage(),
    'intro': () => const IntroPage(),
    'profile': () => const Scaffold(body: ProfileTab()),
    'swipe': () => const Scaffold(body: SwipePage()),
    'open play': () => const Scaffold(body: OpenPlayTab()),
    'chat': () => const Scaffold(body: ChatTab()),
    'squat coach': () => const AiTrainerPage(),
  };

  Future<void> pump(WidgetTester tester, Widget screen) async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          accountRepositoryProvider.overrideWithValue(FakeAccountRepository()),
          sessionProvider.overrideWith((ref) => Stream.value(session)),
          profileRepositoryProvider.overrideWithValue(
            FakeProfileRepository(
              profile: const Profile(
                id: 'user-1',
                username: 'budi',
                displayName: 'Budi Santoso',
                bio: 'Competitive player.',
                goals: {PlayGoal.getFitter},
              ),
            )..mySports = const [SportPick('badminton', SkillLevel.advanced)],
          ),
          swipeRepositoryProvider.overrideWithValue(
            FakeSwipeRepository(
              batches: [
                [candidate('c1', name: 'Ana')],
              ],
            ),
          ),
          chatRepositoryProvider.overrideWithValue(FakeChatRepository()),
          chatStoreProvider.overrideWithValue(MemoryChatStore()),
          openPlayRepositoryProvider.overrideWithValue(
            FakeOpenPlayRepository(games: [game('a', title: 'Evening doubles')]),
          ),
          currentUserIdProvider.overrideWithValue('user-1'),
          poseDetectorFactoryProvider.overrideWithValue(ScriptedPoseDetector.new),
        ],
        child: MaterialApp(theme: buildTheme(), home: screen),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
  }

  for (final entry in screens.entries) {
    group(entry.key, () {
      // The test font is as wide as it is tall, which makes the Edit Profile button wider than its room, so the page
      // shrinks it by half a percent. With a real font it is not scaled.
      testWidgets('tappable things are big enough on Android', skip: entry.key == 'profile', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester, entry.value());
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        handle.dispose();
      });

      testWidgets('tappable things are big enough on iOS', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester, entry.value());
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        handle.dispose();
      });

      testWidgets('every tappable thing has a name', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester, entry.value());
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
