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
      expect(jsonDecode(sent.single.body), {'p_sport': 'tennis', 'p_mine': false});
    });

    test('sends a null sport when no filter is chosen', () async {
      await repo.fetchUpcoming();
      expect(jsonDecode(sent.single.body), {'p_sport': null, 'p_mine': false});
    });

    test('asks for only my games when told to, and says so together with a sport', () async {
      await repo.fetchUpcoming(mine: true);
      expect(jsonDecode(sent.single.body), {'p_sport': null, 'p_mine': true});

      sent.clear();
      await repo.fetchUpcoming(sport: 'tennis', mine: true);
      expect(jsonDecode(sent.single.body), {'p_sport': 'tennis', 'p_mine': true});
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
      expect(g.hostId, 'h1');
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

  group('leave', () {
    test('calls leave_open_play with the game id', () async {
      respond = (_) => http.Response('', 204);
      await repo.leave('g1');

      expect(sent.single.url.path, '/rest/v1/rpc/leave_open_play');
      expect(jsonDecode(sent.single.body), {'p_open_play_id': 'g1'});
    });

    for (final (code, kind) in [
      ('OP002', OpenPlayFailureKind.started),
      ('OP003', OpenPlayFailureKind.notFound),
      ('OP004', OpenPlayFailureKind.host),
    ]) {
      test('maps $code to $kind', () async {
        respond = (_) => json({'code': code, 'message': 'internal text', 'details': null, 'hint': null}, status: 400);
        await expectLater(repo.leave('g1'), throwsA(isA<OpenPlayFailure>().having((e) => e.kind, 'kind', kind)));
      });
    }

    test('an unknown error says nothing about the server', () async {
      respond = (_) =>
          json({'code': 'XX000', 'message': 'secret internals', 'details': null, 'hint': null}, status: 400);
      await expectLater(
        repo.leave('g1'),
        throwsA(
          isA<OpenPlayFailure>()
              .having((e) => e.kind, 'kind', OpenPlayFailureKind.unknown)
              .having((e) => e.message, 'message', allOf(contains('leave'), isNot(contains('secret')))),
        ),
      );
    });
  });

  group('fetchParticipants', () {
    test('asks for one game, earliest joiner (the host) first, with their profiles', () async {
      respond = (_) => json([
        {
          'joined_at': '2026-11-10T01:00:00+00:00',
          'profiles': {'id': 'h1', 'username': 'dev_rani', 'display_name': 'Rani'},
        },
        {
          'joined_at': '2026-11-10T02:00:00+00:00',
          'profiles': {'id': 'u2', 'username': 'dev_dimas', 'display_name': 'Dimas'},
        },
      ]);

      final people = await repo.fetchParticipants('g1');

      final query = sent.single.url.queryParameters;
      expect(sent.single.url.path, '/rest/v1/open_play_participants');
      expect(query['open_play_id'], 'eq.g1');
      expect(query['order'], startsWith('joined_at.asc'));
      expect(people.map((p) => (p.id, p.displayName, p.username)), [
        ('h1', 'Rani', 'dev_rani'),
        ('u2', 'Dimas', 'dev_dimas'),
      ]);
    });
  });

  group('update', () {
    Future<void> update() => repo.update(
      'g1',
      title: 'Doubles night',
      startsAt: DateTime.utc(2026, 11, 20, 11),
      venue: 'GOR Senayan',
      maxPlayers: 6,
    );

    test('calls update_open_play with the argument names the function declares', () async {
      respond = (_) => http.Response('', 204);
      await update();

      expect(sent.single.url.path, '/rest/v1/rpc/update_open_play');
      // The same names are pinned on the SQL side in supabase/tests/database/open_play_manage.test.sql.
      expect(jsonDecode(sent.single.body), {
        'p_open_play_id': 'g1',
        'p_title': 'Doubles night',
        'p_starts_at': '2026-11-20T11:00:00.000Z',
        'p_venue_name': 'GOR Senayan',
        'p_max_players': 6,
      });
    });

    for (final (code, kind, text) in [
      ('OP002', OpenPlayFailureKind.started, 'This game has already started.'),
      ('OP003', OpenPlayFailureKind.notFound, 'This game is no longer available.'),
      ('OP005', OpenPlayFailureKind.notHost, 'Only the host can change this game.'),
      ('OP006', OpenPlayFailureKind.invalid, 'More players have already joined than that.'),
      ('OP007', OpenPlayFailureKind.invalid, 'The start time must be in the future.'),
      ('23514', OpenPlayFailureKind.invalid, 'Check the title, venue and number of players.'),
    ]) {
      test('maps $code to $kind with a message the person can act on', () async {
        respond = (_) => json({'code': code, 'message': 'internal text', 'details': null, 'hint': null}, status: 400);
        await expectLater(
          update(),
          throwsA(isA<OpenPlayFailure>().having((e) => e.kind, 'kind', kind).having((e) => e.message, 'message', text)),
        );
      });
    }

    test('an unknown error says nothing about the server', () async {
      respond = (_) =>
          json({'code': 'XX000', 'message': 'secret internals', 'details': null, 'hint': null}, status: 400);
      await expectLater(
        update(),
        throwsA(
          isA<OpenPlayFailure>()
              .having((e) => e.kind, 'kind', OpenPlayFailureKind.unknown)
              .having((e) => e.message, 'message', allOf(contains('save'), isNot(contains('secret')))),
        ),
      );
    });
  });

  group('cancel', () {
    test('calls cancel_open_play with the game id', () async {
      respond = (_) => http.Response('', 204);
      await repo.cancel('g1');

      expect(sent.single.url.path, '/rest/v1/rpc/cancel_open_play');
      expect(jsonDecode(sent.single.body), {'p_open_play_id': 'g1'});
    });

    for (final (code, kind) in [
      ('OP002', OpenPlayFailureKind.started),
      ('OP003', OpenPlayFailureKind.notFound),
      ('OP005', OpenPlayFailureKind.notHost),
    ]) {
      test('maps $code to $kind', () async {
        respond = (_) => json({'code': code, 'message': 'internal text', 'details': null, 'hint': null}, status: 400);
        await expectLater(repo.cancel('g1'), throwsA(isA<OpenPlayFailure>().having((e) => e.kind, 'kind', kind)));
      });
    }

    test('an unknown error says nothing about the server', () async {
      respond = (_) =>
          json({'code': 'XX000', 'message': 'secret internals', 'details': null, 'hint': null}, status: 400);
      await expectLater(
        repo.cancel('g1'),
        throwsA(
          isA<OpenPlayFailure>().having(
            (e) => e.message,
            'message',
            allOf(contains('cancel'), isNot(contains('secret'))),
          ),
        ),
      );
    });
  });

  group('create', () {
    Future<void> create() => repo.create(
      sport: 'badminton',
      title: 'Evening doubles',
      startsAt: DateTime.utc(2026, 11, 14, 11),
      venue: 'GOR Senayan',
      maxPlayers: 4,
    );

    test('inserts only the columns clients may write, and never a host', () async {
      respond = (_) => http.Response('', 201);
      await create();

      expect(sent.single.method, 'POST');
      expect(sent.single.url.path, '/rest/v1/open_plays');
      expect(jsonDecode(sent.single.body), {
        'sport_slug': 'badminton',
        'title': 'Evening doubles',
        'starts_at': '2026-11-14T11:00:00.000Z',
        'venue_name': 'GOR Senayan',
        'max_players': 4,
      });
    });

    test('sends the start as UTC even when given in local time', () async {
      respond = (_) => http.Response('', 201);
      await repo.create(
        sport: 'badminton',
        title: 't',
        startsAt: DateTime.utc(2026, 11, 14, 11).toLocal(),
        venue: 'v',
        maxPlayers: 2,
      );
      expect(jsonDecode(sent.single.body)['starts_at'], '2026-11-14T11:00:00.000Z');
    });

    for (final (code, text) in [
      ('42501', 'The start time must be in the future.'),
      ('23514', 'Check the title, venue and number of players.'),
    ]) {
      test('maps $code to a message the person can act on', () async {
        respond = (_) => json({'code': code, 'message': 'internal text', 'details': null, 'hint': null}, status: 400);
        await expectLater(create(), throwsA(isA<OpenPlayFailure>().having((e) => e.message, 'message', text)));
      });
    }

    test('an unknown error says nothing about the server', () async {
      respond = (_) =>
          json({'code': 'XX000', 'message': 'secret internals', 'details': null, 'hint': null}, status: 400);
      await expectLater(
        create(),
        throwsA(
          isA<OpenPlayFailure>()
              .having((e) => e.kind, 'kind', OpenPlayFailureKind.unknown)
              .having((e) => e.message, 'message', allOf(contains('create'), isNot(contains('secret')))),
        ),
      );
    });
  });

  test('a game is full when its players reach the maximum', () {
    final g = OpenPlay(
      id: 'g',
      hostId: 'h1',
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
