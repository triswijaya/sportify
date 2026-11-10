import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/swipe/data/candidate.dart';
import 'package:sportify/features/swipe/data/swipe_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs the real [SwipeRepository] against a fake HTTP layer, so the requests it
/// builds and the answers it reads can be checked without a server.
void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) respond;
  late SwipeRepository repo;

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
    repo = SwipeRepository(client);
  });

  http.Response json(Object body, {int status = 200}) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  group('fetchCandidates', () {
    test('sends the argument names the database function declares', () async {
      await repo.fetchCandidates(limit: 10, sport: 'tennis');

      expect(sent.single.method, 'POST');
      expect(sent.single.url.path, '/rest/v1/rpc/swipe_candidates');
      final body = jsonDecode(sent.single.body) as Map<String, dynamic>;
      // The same names are pinned on the SQL side in supabase/tests/database/swipe_candidates.test.sql.
      expect(body, {'p_limit': 10, 'p_sport': 'tennis'});
    });

    test('sends a null sport when no filter is chosen', () async {
      await repo.fetchCandidates();
      final body = jsonDecode(sent.single.body) as Map<String, dynamic>;
      expect(body, {'p_limit': 20, 'p_sport': null});
    });

    test('reads a candidate with its sports, goals and score', () async {
      respond = (_) => json([
            {
              'id': 'c1',
              'username': 'dev_rani',
              'display_name': 'Rani',
              'bio': 'Weekend shuttle fan',
              'goals': ['meet_new_people', 'stay_active'],
              'sports': [
                {'sport': 'badminton', 'name': 'Badminton', 'level': 'intermediate'},
                {'sport': 'running', 'name': 'Running', 'level': 'beginner'},
              ],
              'score': 100,
            },
          ]);
      final people = await repo.fetchCandidates();

      final rani = people.single;
      expect(rani.id, 'c1');
      expect(rani.displayName, 'Rani');
      expect(rani.bio, 'Weekend shuttle fan');
      expect(rani.score, 100);
      expect(rani.goals, [PlayGoal.meetNewPeople, PlayGoal.stayActive]);
      expect(rani.sports.map((s) => (s.slug, s.name, s.level)), [
        ('badminton', 'Badminton', SkillLevel.intermediate),
        ('running', 'Running', SkillLevel.beginner),
      ]);
    });

    test('does not break when the database knows a goal or level the app does not yet', () async {
      respond = (_) => json([
            {
              'id': 'c1',
              'username': 'x',
              'display_name': 'X',
              'bio': null,
              'goals': ['just_for_fun', 'a_goal_added_later'],
              'sports': [
                {'sport': 'badminton', 'name': 'Badminton', 'level': 'a_level_added_later'},
              ],
              'score': 50,
            },
          ]);
      final person = (await repo.fetchCandidates()).single;

      expect(person.goals, [PlayGoal.justForFun]);
      // A sport whose level the app cannot show is left out rather than shown wrongly.
      expect(person.sports, isEmpty);
      expect(person.bio, isNull);
    });
  });

  group('swipe', () {
    test('sends the argument names the database function declares', () async {
      respond = (_) => json(false);
      await repo.swipe('c1', SwipeChoice.like);

      expect(sent.single.url.path, '/rest/v1/rpc/swipe');
      // The same names are pinned on the SQL side in supabase/tests/database/swipes.test.sql.
      expect(jsonDecode(sent.single.body), {'p_target_id': 'c1', 'p_choice': 'like'});
    });

    test('a pass is sent as "pass"', () async {
      respond = (_) => json(false);
      await repo.swipe('c1', SwipeChoice.pass);
      expect((jsonDecode(sent.single.body) as Map)['p_choice'], 'pass');
    });

    test('returns whether the two of you now match', () async {
      respond = (_) => json(true);
      expect(await repo.swipe('c1', SwipeChoice.like), isTrue);

      respond = (_) => json(false);
      expect(await repo.swipe('c2', SwipeChoice.like), isFalse);
    });
  });
}
