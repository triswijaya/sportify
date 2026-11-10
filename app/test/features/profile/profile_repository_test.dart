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
      respond = (_) => json({'code': 'ON002', 'message': 'choose 1 to 3 different active sports', 'details': null, 'hint': null}, status: 400);

      await expectLater(
        repo.completeOnboarding(username: 'tris', displayName: 'Tris', bio: null, picks: const [], goals: {PlayGoal.justForFun}),
        throwsA(isA<ProfileFailure>().having((f) => f.kind, 'kind', ProfileFailureKind.invalidSports)),
      );
    });
  });
}
