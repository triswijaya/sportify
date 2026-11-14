// A way to look at the app on a simulator without a backend: the real app, wired to the test fakes.
// flutter run -d <simulator> -t test/dev/preview_main.dart [--dart-define=SIGNED_OUT=true] [--dart-define=ONBOARDING=true] [--dart-define=SCRIPTED_POSE=true]
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportify/app.dart';
import 'package:sportify/features/ai_trainer/state/pose_providers.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/chat/data/chat_models.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:sportify/features/chat/data/chat_store.dart';
import 'package:sportify/features/chat/state/chat_providers.dart';
import 'package:sportify/features/open_play/data/game_chat_repository.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';
import 'package:sportify/features/push/data/device_repository.dart';
import 'package:sportify/features/push/data/push_service.dart';
import 'package:sportify/features/swipe/data/swipe_repository.dart';
import 'package:sportify/features/venues/data/venue_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/candidates.dart';
import 'scripted_pose_detector.dart';
import '../support/fake_auth_repository.dart';
import '../support/fake_chat_repository.dart';
import '../support/fake_game_chat_repository.dart';
import '../support/fake_open_play_repository.dart';
import '../support/fake_profile_repository.dart';
import '../support/fake_push.dart';
import '../support/fake_swipe_repository.dart';
import '../support/fake_venue_repository.dart';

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
  final soon = DateTime.now().toUtc().add(const Duration(days: 2));
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        venueRepositoryProvider.overrideWithValue(
          FakeVenueRepository(
            venues: [
              venue('harborfield', name: 'Harborfield Sports Complex', area: 'Downtown', rating: 4.8, reviews: 4),
              venue('bsd-sports-center', name: 'BSD Sports Center', area: 'BSD City', rating: 4.5, reviews: 2),
              venue('riverside', name: 'Riverside Basketball Court', area: 'Gatot Subroto', rating: 4.6, reviews: 2),
            ],
          ),
        ),
        profileRepositoryProvider.overrideWithValue(
          (FakeProfileRepository(
              profile: const bool.fromEnvironment('ONBOARDING')
                  ? null
                  : const Profile(
                      id: 'user-1',
                      username: 'budi',
                      displayName: 'Budi Santoso',
                      bio: 'Competitive player. Badminton & Basketball fanatic. Jakarta based.',
                      goals: {PlayGoal.getFitter, PlayGoal.hostGames, PlayGoal.meetNewPeople},
                    ),
            )
            ..mySports = const [
              SportPick('badminton', SkillLevel.advanced),
              SportPick('basketball', SkillLevel.intermediate),
              SportPick('running', SkillLevel.beginner),
            ]),
        ),
        swipeRepositoryProvider.overrideWithValue(
          (FakeSwipeRepository(
            batches: [
              [candidate('c1', name: 'Ana')],
            ],
          )..matches.add('c1')),
        ),
        chatRepositoryProvider.overrideWithValue(
          FakeChatRepository(
            myId: 'user-1',
            history: {
              'u3': [
                for (final (i, m) in [
                  ('u3', 'Hey! We matched on Badminton, nice!', 3, 16),
                  ('user-1', "Hey Sari! Yeah, let's play sometime?", 3, 18),
                  ('u3', 'Sounds good! Are you free this weekend?', 2, 10),
                  ('user-1', 'Saturday morning works for me!', 2, 11),
                  ('u3', "Perfect, let's meet at the court", 0, 9),
                ].indexed)
                  Message(
                    id: 'm$i',
                    seq: i + 1,
                    senderId: m.$1,
                    body: m.$2,
                    createdAt: DateTime.now().subtract(Duration(days: m.$3)).copyWith(hour: m.$4, minute: 10).toUtc(),
                    clientId: 'c$i',
                  ),
              ],
            },
            conversations: [
              Conversation(otherId: 'u1', username: 'rani', displayName: 'Rani', matchedAt: DateTime.now().toUtc()),
              Conversation(
                otherId: 'u2',
                username: 'dimas',
                displayName: 'Dimas Wijaya',
                matchedAt: DateTime.now().toUtc(),
                lastBody: 'Morning Basketball open play? check the court',
                lastAt: DateTime.now().toUtc().subtract(const Duration(days: 2)),
                lastSenderId: 'u2',
              ),
              Conversation(
                otherId: 'u3',
                username: 'sari',
                displayName: 'Sari Dewi',
                matchedAt: DateTime.now().toUtc(),
                lastBody: "Perfect, let's meet at the court",
                lastAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
                lastSenderId: 'user-1',
              ),
            ],
          ),
        ),
        chatStoreProvider.overrideWithValue(MemoryChatStore()),
        openPlayRepositoryProvider.overrideWithValue(
          FakeOpenPlayRepository(
            games: [
              game(
                'g1',
                hostId: 'user-1',
                title: 'Morning Basketball Session',
                sportSlug: 'basketball',
                sportName: 'Basketball',
                joined: true,
                players: 4,
                maxPlayers: 10,
                startsAt: soon,
              ).copyWith(),
              game(
                'g2',
                title: 'Sunday Badminton Doubles',
                players: 2,
                maxPlayers: 6,
                startsAt: soon.add(const Duration(days: 1)),
              ),
            ],
          ),
        ),
        gameChatRepositoryProvider.overrideWithValue(FakeGameChatRepository()),
        pushServiceProvider.overrideWithValue(FakePushService()),
        deviceRepositoryProvider.overrideWithValue(FakeDeviceRepository()),
        if (const bool.fromEnvironment('SCRIPTED_POSE'))
          poseDetectorFactoryProvider.overrideWithValue(ScriptedPoseDetector.new),
        sessionProvider.overrideWith((ref) => Stream.value(const bool.fromEnvironment('SIGNED_OUT') ? null : session)),
      ],
      child: const SportifyApp(),
    ),
  );
}
