import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs the real [ProfileRepository] against a fake HTTP layer, so the requests it
/// builds (URL, query, body) can be checked without a server.
void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) respond;
  late ProfileRepository repo;

  setUp(() {
    sent = [];
    respond = (_) => http.Response('[]', 200, headers: {'content-type': 'application/json'});
    final client = SupabaseClient(
      'http://127.0.0.1:54321',
      'sb_publishable_test',
      httpClient: MockClient((request) async {
        sent.add(request);
        final reply = respond(request);
        // A real HTTP client always links the response to its request, and Postgrest reads it.
        return http.Response(reply.body, reply.statusCode, headers: reply.headers, request: request);
      }),
    );
    repo = ProfileRepository(client);
  });

  http.Response json(Object body, {int status = 200}) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  group('fetchProfile', () {
    test('reads the goals the database knows and skips ones this app version does not', () async {
      respond = (_) => json({
        'id': 'u1',
        'username': 'tris',
        'display_name': 'Tris',
        'bio': null,
        'goals': ['get_fitter', 'from_the_future', 'host_games'],
      });
      final profile = (await repo.fetchProfile('u1'))!;

      expect(sent.single.url.queryParameters['select'], contains('goals'));
      expect(profile.goals, {PlayGoal.getFitter, PlayGoal.hostGames});
    });
  });

  group('fetchMySports', () {
    test('reads my sports and levels, asking only for my own rows', () async {
      respond = (_) => json([
        {'sport_slug': 'badminton', 'skill_level': 'advanced'},
        {'sport_slug': 'running', 'skill_level': 'beginner'},
      ]);
      final sports = await repo.fetchMySports('u1');

      final query = sent.single.url.queryParameters;
      expect(sent.single.url.path, '/rest/v1/profile_sports');
      expect(query['profile_id'], 'eq.u1');
      expect(sports.map((p) => (p.slug, p.level)), [
        ('badminton', SkillLevel.advanced),
        ('running', SkillLevel.beginner),
      ]);
    });

    test('a level this app version does not know falls back to beginner instead of crashing', () async {
      respond = (_) => json([
        {'sport_slug': 'badminton', 'skill_level': 'legend'},
      ]);
      expect((await repo.fetchMySports('u1')).single.level, SkillLevel.beginner);
    });
  });

  group('updateProfile', () {
    test('changes only the name and bio of my own row', () async {
      respond = (_) => http.Response('', 204);
      await repo.updateProfile('u1', displayName: 'Tris W', bio: 'Plays on Sundays');

      expect(sent.single.method, 'PATCH');
      expect(sent.single.url.queryParameters['id'], 'eq.u1');
      expect(jsonDecode(sent.single.body), {'display_name': 'Tris W', 'bio': 'Plays on Sundays'});
    });

    test('an empty bio is sent as null, so "has a bio" keeps one meaning', () async {
      respond = (_) => http.Response('', 204);
      await repo.updateProfile('u1', displayName: 'Tris', bio: null);
      expect(jsonDecode(sent.single.body)['bio'], isNull);
    });

    test('a value the database refuses comes back as a message', () async {
      respond = (_) => json({'code': '23514', 'message': 'internal', 'details': null, 'hint': null}, status: 400);
      await expectLater(
        repo.updateProfile('u1', displayName: 'Tris', bio: null),
        throwsA(isA<ProfileFailure>().having((e) => e.kind, 'kind', ProfileFailureKind.invalidProfile)),
      );
    });

    test('an unknown error says nothing about the server', () async {
      respond = (_) => json({'code': 'XX000', 'message': 'secret', 'details': null, 'hint': null}, status: 400);
      await expectLater(
        repo.updateProfile('u1', displayName: 'Tris', bio: null),
        throwsA(isA<ProfileFailure>().having((e) => e.message, 'message', isNot(contains('secret')))),
      );
    });
  });

  group('fetchSports', () {
    test('asks for active sports in catalog order, smallest sort_order first', () async {
      respond = (_) => json([
        {'slug': 'badminton', 'name': 'Badminton'},
        {'slug': 'football', 'name': 'Football'},
      ]);
      final sports = await repo.fetchSports();

      final query = sent.single.url.queryParameters;
      // The Dart client sorts descending unless told otherwise (see README, Gotchas).
      // The client appends ".nullslast", which makes no difference: sort_order is never null.
      expect(query['order'], startsWith('sort_order.asc'));
      expect(query['is_active'], 'eq.true');
      expect(sports.map((s) => s.slug), ['badminton', 'football']);
    });
  });

  group('fetchProfile', () {
    test('reads only the signed-in user\'s row and maps the columns', () async {
      respond = (_) => json({'id': 'u1', 'username': 'tris', 'display_name': 'Tris', 'bio': null});
      final profile = await repo.fetchProfile('u1');

      expect(sent.single.url.path, '/rest/v1/profiles');
      expect(sent.single.url.queryParameters['id'], 'eq.u1');
      expect(profile?.username, 'tris');
      expect(profile?.displayName, 'Tris');
    });
  });

  group('completeOnboarding', () {
    test('sends exactly the argument names the database function declares', () async {
      respond = (_) => http.Response('', 204);
      await repo.completeOnboarding(
        username: 'tris_w',
        displayName: 'Tris',
        bio: null,
        picks: const [SportPick('badminton', SkillLevel.advanced), SportPick('running', SkillLevel.beginner)],
        goals: {PlayGoal.hostGames, PlayGoal.getFitter},
      );

      expect(sent.single.method, 'POST');
      expect(sent.single.url.path, '/rest/v1/rpc/complete_onboarding');
      final body = jsonDecode(sent.single.body) as Map<String, dynamic>;

      // The same list is pinned on the SQL side in supabase/tests/database/onboarding.test.sql.
      expect(body.keys.toSet(), {'p_username', 'p_display_name', 'p_bio', 'p_sports', 'p_goals'});
      expect(body['p_username'], 'tris_w');
      expect(body['p_bio'], isNull);
      expect(body['p_sports'], [
        {'sport': 'badminton', 'level': 'advanced'},
        {'sport': 'running', 'level': 'beginner'},
      ]);
      expect(body['p_goals'], ['host_games', 'get_fitter']);
    });

    test('turns a database error code into a failure the screen can show', () async {
      respond = (_) => json({
        'code': 'ON002',
        'message': 'choose 1 to 3 different active sports',
        'details': null,
        'hint': null,
      }, status: 400);

      await expectLater(
        repo.completeOnboarding(
          username: 'tris',
          displayName: 'Tris',
          bio: null,
          picks: const [],
          goals: {PlayGoal.justForFun},
        ),
        throwsA(isA<ProfileFailure>().having((f) => f.kind, 'kind', ProfileFailureKind.invalidSports)),
      );
    });
  });
}
