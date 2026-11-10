import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/open_play/data/open_play.dart';
import 'package:sportify/features/open_play/data/open_play_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs the real [OpenPlayRepository] against a fake HTTP layer.
void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) respond;
  late OpenPlayRepository repo;

  http.Response json(Object? body, {int status = 200}) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  setUp(() {
    sent = [];
    respond = (_) => json([]);
    final client = SupabaseClient(
      'http://127.0.0.1:54321',
      'sb_publishable_test',
      httpClient: MockClient((request) async {
        sent.add(request);
        final reply = respond(request);
        return http.Response(reply.body, reply.statusCode, headers: reply.headers, request: request);
      }),
    );
    repo = OpenPlayRepository(client);
  });

  group('fetchUpcoming', () {
    test('sends the argument name the database function declares', () async {
      await repo.fetchUpcoming(sport: 'tennis');

      expect(sent.single.url.path, '/rest/v1/rpc/open_plays_upcoming');
      // The same name is pinned on the SQL side in supabase/tests/database/open_play_list.test.sql.
      expect(jsonDecode(sent.single.body), {'p_sport': 'tennis'});
    });

    test('sends a null sport when no filter is chosen', () async {
      await repo.fetchUpcoming();
      expect(jsonDecode(sent.single.body), {'p_sport': null});
    });

    test('reads a game with its counts and whether I am in it', () async {
      respond = (_) => json([
        {
          'id': 'g1',
          'host_id': 'h1',
          'host_name': 'Rani',
          'sport_slug': 'badminton',
          'sport_name': 'Badminton',
          'title': 'Evening doubles',
          'starts_at': '2026-11-14T11:00:00+00:00',
          'venue_name': 'GOR Senayan',
          'max_players': 4,
          'players': 3,
          'joined': true,
        },
      ]);

      final g = (await repo.fetchUpcoming()).single;
      expect(g.id, 'g1');
      expect(g.hostName, 'Rani');
      expect(g.sportName, 'Badminton');
      expect(g.startsAt, DateTime.utc(2026, 11, 14, 11));
      expect(g.startsAt.isUtc, isTrue);
      expect((g.players, g.maxPlayers, g.joined), (3, 4, true));
      expect(g.isFull, isFalse);
    });
  });

  group('join', () {
    test('calls join_open_play with the game id', () async {
      respond = (_) => http.Response('', 204);
      await repo.join('g1');

      expect(sent.single.url.path, '/rest/v1/rpc/join_open_play');
      expect(jsonDecode(sent.single.body), {'p_open_play_id': 'g1'});
    });

    for (final (code, kind) in [
      ('OP001', OpenPlayFailureKind.full),
      ('OP002', OpenPlayFailureKind.started),
      ('OP003', OpenPlayFailureKind.notFound),
    ]) {
      test('maps $code to $kind', () async {
        respond = (_) => json({'code': code, 'message': 'internal text', 'details': null, 'hint': null}, status: 400);
        await expectLater(repo.join('g1'), throwsA(isA<OpenPlayFailure>().having((e) => e.kind, 'kind', kind)));
      });
    }

    test('an unknown error says nothing about the server', () async {
      respond = (_) =>
          json({'code': 'XX000', 'message': 'secret internals', 'details': null, 'hint': null}, status: 400);
      await expectLater(
        repo.join('g1'),
        throwsA(
          isA<OpenPlayFailure>()
              .having((e) => e.kind, 'kind', OpenPlayFailureKind.unknown)
              .having((e) => e.message, 'message', isNot(contains('secret'))),
        ),
      );
    });
  });

  test('a game is full when its players reach the maximum', () {
    final g = OpenPlay(
      id: 'g',
      hostName: 'h',
      sportSlug: 's',
      sportName: 'S',
      title: 't',
      startsAt: _noon,
      venueName: 'v',
      maxPlayers: 2,
      players: 2,
      joined: false,
    );
    expect(g.isFull, isTrue);
    expect(g.copyWith(players: 1).isFull, isFalse);
  });

  test('formatStart writes the weekday, date and time', () {
    expect(formatStart(DateTime(2026, 11, 14, 18, 5)), 'Sat 14 Nov, 18:05');
    expect(formatStart(DateTime(2026, 12, 1, 7, 0)), 'Tue 1 Dec, 07:00');
  });
}

final _noon = DateTime.utc(2026, 11, 14, 12);
