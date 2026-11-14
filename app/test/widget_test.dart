import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/app.dart';
import 'package:sportify/features/ai_trainer/state/pose_providers.dart';
import 'package:sportify/features/ai_trainer/ui/ai_trainer_page.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/auth/ui/auth_page.dart';
import 'package:sportify/features/home/state/home_tab.dart';
import 'package:sportify/features/home/ui/floating_nav.dart';
import 'package:sportify/features/home/ui/home_page.dart';
import 'package:sportify/features/open_play/data/game_chat_repository.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/open_play/ui/game_chat_page.dart';
import 'package:sportify/features/chat/ui/conversation_page.dart';
import 'package:sportify/features/push/data/device_repository.dart';
import 'package:sportify/features/push/data/push_service.dart';
import 'package:sportify/features/onboarding/ui/onboarding_page.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';
import 'package:sportify/features/swipe/data/swipe_repository.dart';
import 'package:sportify/features/chat/data/chat_models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/candidates.dart';
import 'support/fake_auth_repository.dart';
import 'support/fake_chat_repository.dart';
import 'support/fake_game_chat_repository.dart';
import 'support/fake_open_play_repository.dart';
import 'support/fake_pose_detector.dart';
import 'support/fake_push.dart';
import 'support/fake_profile_repository.dart';
import 'support/fake_swipe_repository.dart';

final _session = Session(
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

const _profile = Profile(id: 'user-1', username: 'tris', displayName: 'Tris');

Widget _app(
  Stream<Session?> sessions, {
  FakeAuthRepository? auth,
  FakeProfileRepository? profiles,
  FakeSwipeRepository? swipes,
  FakeChatRepository? chats,
  FakeOpenPlayRepository? openPlays,
  FakePushService? push,
  FakeDeviceRepository? devices,
  FakePoseDetector? pose,
}) => ProviderScope(
  overrides: [
    authRepositoryProvider.overrideWithValue(auth ?? FakeAuthRepository()),
    profileRepositoryProvider.overrideWithValue(profiles ?? FakeProfileRepository(profile: _profile)),
    swipeRepositoryProvider.overrideWithValue(swipes ?? FakeSwipeRepository()),
    chatRepositoryProvider.overrideWithValue(chats ?? FakeChatRepository()),
    chatStoreProvider.overrideWithValue(MemoryChatStore()),
    openPlayRepositoryProvider.overrideWithValue(openPlays ?? FakeOpenPlayRepository()),
    gameChatRepositoryProvider.overrideWithValue(FakeGameChatRepository()),
    pushServiceProvider.overrideWithValue(push ?? FakePushService()),
    deviceRepositoryProvider.overrideWithValue(devices ?? FakeDeviceRepository()),
    poseDetectorFactoryProvider.overrideWithValue(() => pose ?? FakePoseDetector()),
    sessionProvider.overrideWith((ref) => sessions),
  ],
  child: const SportifyApp(),
);

void main() {
  // Everyone in these tests has been through the intro already; the intro has tests of its own.
  setUp(() {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({'intro_seen': true});
  });

  testWidgets('shows a spinner until the session is known', (tester) async {
    final never = Stream<Session?>.multi((_) {});
    await tester.pumpWidget(_app(never));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('signed out: opens on the sign-in page', (tester) async {
    await tester.pumpWidget(_app(Stream.value(null)));
    await tester.pumpAndSettle(); // the intro flag is read from the disk first

    expect(find.byType(AuthPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
  });

  testWidgets('signed in with a profile: opens on the home page', (tester) async {
    await tester.pumpWidget(_app(Stream.value(_session)));
    await tester.pumpAndSettle();

    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(AuthPage), findsNothing);
  });

  testWidgets('signed in without a profile: opens on onboarding', (tester) async {
    await tester.pumpWidget(_app(Stream.value(_session), profiles: FakeProfileRepository()));
    await tester.pumpAndSettle();

    expect(find.byType(OnboardingPage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
  });

  testWidgets('finishing onboarding moves straight to the home page', (tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final profiles = FakeProfileRepository();
    await tester.pumpWidget(_app(Stream.value(_session), profiles: profiles));
    await tester.pumpAndSettle();

    Future<void> next() async {
      await tester.tap(find.byKey(const Key('continue')));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byKey(const Key('sport-badminton')));
    await tester.pump();
    await next();
    await next();
    await tester.tap(find.byKey(const Key('goal-host_games')));
    await tester.pump();
    await next();
    await tester.enterText(find.byKey(const Key('displayName')), 'Tris');
    await tester.enterText(find.byKey(const Key('username')), 'tris');
    await next();

    expect(profiles.onboardingCalls, hasLength(1));
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(OnboardingPage), findsNothing);
  });

  testWidgets('a profile that cannot be loaded shows an error at once and Try again recovers', (tester) async {
    final profiles = FakeProfileRepository(profile: _profile)..fetchError = StateError('offline');
    await tester.pumpWidget(_app(Stream.value(_session), profiles: profiles));
    await tester.pumpAndSettle();

    expect(find.text('Could not load your profile.'), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);

    profiles.fetchError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('the profile error page always offers a way out: sign out', (tester) async {
    final profiles = FakeProfileRepository(profile: _profile)..fetchError = StateError('offline');
    final auth = FakeAuthRepository();
    await tester.pumpWidget(_app(Stream.value(_session), auth: auth, profiles: profiles));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign out'));
    await tester.pump();

    expect(auth.calls, ['signOut']);
  });

  testWidgets('the app follows the session: signing out returns to the sign-in page', (tester) async {
    final sessions = Stream<Session?>.fromIterable([_session, null]);
    await tester.pumpWidget(_app(sessions));
    await tester.pumpAndSettle();

    expect(find.byType(AuthPage), findsOneWidget);
  });

  testWidgets('the home page opens on the dashboard, with the floating bar below it', (tester) async {
    final swipes = FakeSwipeRepository(
      batches: [
        [candidate('c1', name: 'Ana')],
      ],
    );
    await tester.pumpWidget(_app(Stream.value(_session), swipes: swipes));
    await tester.pumpAndSettle();

    expect(find.text('Hi, Tris 👋'), findsOneWidget);
    for (final label in ['AI Trainer', 'Swipe', 'Dashboard', 'Socials', 'Profile']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    await tester.tap(find.byKey(const Key('nav-swipe')));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);
  });

  testWidgets('AI Trainer opens the squat coach, and leaving it closes the camera', (tester) async {
    final pose = FakePoseDetector();
    await tester.pumpWidget(_app(Stream.value(_session), pose: pose));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav-aiTrainer')));
    await tester.pumpAndSettle();
    expect(find.byType(AiTrainerPage), findsOneWidget);
    expect(pose.starts, 1);

    await tester.tap(find.byKey(const Key('coach-back')));
    await tester.pumpAndSettle();
    expect(find.byType(AiTrainerPage), findsNothing);
    expect(pose.stops, 1);
  });

  testWidgets('the tabs switch, and the swipe deck is still there when you come back', (tester) async {
    final swipes = FakeSwipeRepository(
      batches: [
        [candidate('c1', name: 'Ana')],
      ],
    );
    final openPlays = FakeOpenPlayRepository(games: [game('g1', title: 'Evening doubles')]);
    await tester.pumpWidget(_app(Stream.value(_session), swipes: swipes, openPlays: openPlays));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('dash-find-game')));
    await tester.pumpAndSettle();
    expect(find.text('Evening doubles'), findsWidgets);

    await tester.tap(find.byKey(const Key('nav-swipe')));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);
    expect(swipes.fetchCalls, hasLength(1)); // the deck was not loaded a second time
  });

  testWidgets('the chat tab lists matches, and opening it again looks for new ones', (tester) async {
    final chats = FakeChatRepository();
    await tester.pumpWidget(_app(Stream.value(_session), chats: chats));
    await tester.pumpAndSettle();
    expect(chats.fetchConversationsCalls, 1);

    await tester.tap(find.byKey(const Key('dash-chat')));
    await tester.pumpAndSettle();
    expect(find.text('No matches yet. Keep swiping!'), findsOneWidget);
    // The tabs stay alive, so opening Chat asks again: a match made on the Swipe tab shows up.
    expect(chats.fetchConversationsCalls, 2);
  });

  testWidgets('the profile tab shows who is signed in and signs out', (tester) async {
    final auth = FakeAuthRepository();
    final devices = FakeDeviceRepository();
    await tester.pumpWidget(_app(Stream.value(_session), auth: auth, devices: devices));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    expect(find.text('@tris'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle(); // this device is taken off my account first, then the session ends
    expect(devices.unregistered, hasLength(1));
    expect(auth.calls, ['signOut']);
  });

  testWidgets('editing my profile updates it without reloading the other tabs', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final swipes = FakeSwipeRepository(
      batches: [
        [candidate('c1', name: 'Ana')],
      ],
    );
    final profiles = FakeProfileRepository(profile: _profile);
    await tester.pumpWidget(_app(Stream.value(_session), swipes: swipes, profiles: profiles));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('edit-name')), 'Tristan');
    profiles.fetchHold = Completer<void>(); // the reload after saving takes a while
    await tester.tap(find.byKey(const Key('edit-save')));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget); // not a splash while it reloads

    profiles.fetchHold!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Tristan'), findsOneWidget);
    expect(find.byType(HomePage), findsOneWidget);
    expect(swipes.fetchCalls, hasLength(1)); // the home page was not rebuilt from scratch
  });

  testWidgets('opening the home page asks to be notified and registers this device', (tester) async {
    final push = FakePushService();
    final devices = FakeDeviceRepository();
    await tester.pumpWidget(_app(Stream.value(_session), push: push, devices: devices));
    await tester.pumpAndSettle();

    expect(push.permissionRequests, 1);
    expect(devices.registered.single.token, push.currentToken);
  });

  testWidgets('tapping a game notification opens that game\'s chat', (tester) async {
    final push = FakePushService();
    final openPlays = FakeOpenPlayRepository(games: [game('g1', title: 'Evening doubles', joined: true)]);
    await tester.pumpWidget(_app(Stream.value(_session), push: push, openPlays: openPlays));
    await tester.pumpAndSettle();

    push.tap(const GameChatTarget('g1'));
    await tester.pumpAndSettle();

    expect(find.byType(GameChatPage), findsOneWidget);
    expect(find.text('Evening doubles'), findsWidgets); // the game's name is the title
  });

  testWidgets('tapping a message notification opens the chat with the sender', (tester) async {
    final push = FakePushService();
    await tester.pumpWidget(_app(Stream.value(_session), push: push));
    await tester.pumpAndSettle();

    push.tap(const DirectChatTarget('u1'));
    await tester.pumpAndSettle();

    expect(find.byType(ConversationPage), findsOneWidget);
  });

  // Phones from a small old one to a big new one, the same on its side, tablets, and a desktop window; and
  // text at the sizes people choose in their accessibility settings. Nothing may overflow or throw, on any
  // tab, with the floating bar always in reach.
  group('every screen fits every size', () {
    const widths = [320.0, 360.0, 390.0, 430.0, 600.0, 768.0, 844.0, 1024.0, 1440.0];
    const textScales = [1.0, 1.5, 2.0];

    for (final width in widths) {
      for (final scale in textScales) {
        testWidgets('${width.toInt()} wide, text ${scale}x', (tester) async {
          tester.view.physicalSize = Size(width, width >= 600 ? 900 : 780);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(() {
            tester.view.reset();
            tester.platformDispatcher.clearTextScaleFactorTestValue();
          });

          final soon = DateTime.now().toUtc().add(const Duration(days: 1));
          final openPlays = FakeOpenPlayRepository(
            games: [
              game('mine', title: 'Evening doubles with a rather long name', joined: true, startsAt: soon),
              for (var i = 0; i < 6; i++)
                game(
                  'g$i',
                  title: 'Sunday smash number $i',
                  startsAt: soon.add(Duration(hours: i + 3)),
                  players: 1 + i % 3,
                ),
            ],
          );
          final chats = FakeChatRepository(
            conversations: [
              for (var i = 0; i < 6; i++)
                Conversation(
                  otherId: 'u$i',
                  username: 'user$i',
                  displayName: 'Someone Called Number $i',
                  matchedAt: DateTime.utc(2026, 11, 10),
                  lastBody: 'See you on the court tomorrow evening, bring water',
                  lastAt: DateTime.utc(2026, 11, 10, 9),
                  lastSenderId: 'u$i',
                ),
            ],
          );
          final swipes = FakeSwipeRepository(
            batches: [
              [candidate('c1', name: 'Ana With A Long Name')],
            ],
          );
          await tester.pumpWidget(_app(Stream.value(_session), openPlays: openPlays, chats: chats, swipes: swipes));
          await tester.pumpAndSettle();

          final container = ProviderScope.containerOf(tester.element(find.byType(HomePage)));
          expect(find.byType(FloatingNav), findsOneWidget);

          for (final tab in AppTab.values) {
            container.read(homeTabProvider.notifier).select(tab);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: '${tab.name} at ${width}x$scale');
          }
        });
      }
    }
  });
}
