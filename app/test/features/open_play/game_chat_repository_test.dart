import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/open_play/data/game_chat_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs the real [GameChatRepository] against a fake HTTP layer, so the requests it builds
/// and the answers it reads can be checked without a server.
void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) respond;
  late GameChatRepository repo;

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
    repo = GameChatRepository(client);
  });

  Map<String, dynamic> row(int seq, String body, {String sender = 'u1', String name = 'Rani', String client = 'c1'}) =>
      {
        'id': 'id-$seq',
        'seq': seq,
        'open_play_id': 'g1',
        'sender_id': sender,
        'body': body,
        'client_id': client,
        'created_at': '2026-11-11T09:00:00+00:00',
        'profiles': {'display_name': name},
      };

  group('fetchMessages pages', () {
    test('the latest page has no lower bound', () async {
      await repo.fetchMessages('g1');

      expect(sent.single.url.queryParameters.containsKey('seq'), isFalse);
    });

    test('an older page asks for the messages before a seq, newest first and one page long', () async {
      await repo.fetchMessages('g1', beforeSeq: 42);

      final query = sent.single.url.queryParameters;
      expect(query['seq'], 'lt.42');
      expect(query['order'], startsWith('seq.desc'));
      expect(query['limit'], '${GameChatRepository.pageSize}');
    });
  });

  group('fetchMessages', () {
    test('asks for one game, the latest page, with the sender names, and returns oldest first', () async {
      // The server answers newest first, as asked.
      respond = (_) => json([row(2, 'second', sender: 'u2', name: 'Dimas'), row(1, 'first')]);

      final messages = await repo.fetchMessages('g1');

      final query = sent.single.url.queryParameters;
      expect(sent.single.url.path, '/rest/v1/game_messages');
      expect(query['open_play_id'], 'eq.g1');
      expect(query['order'], startsWith('seq.desc'));
      expect(query['limit'], '200');
      expect(query['select'], contains('profiles('));
      expect(messages.map((m) => m.body), ['first', 'second']);
      expect(messages.map((m) => m.senderName), ['Rani', 'Dimas']);
      expect(messages.first.createdAt, DateTime.utc(2026, 11, 11, 9));
    });
  });

  group('send', () {
    test('calls send_game_message with the argument names the function declares', () async {
      respond = (_) => json({...row(5, 'hello team')}..remove('profiles'));

      final message = await repo.send('g1', 'hello team', 'client-1');

      expect(sent.single.url.path, '/rest/v1/rpc/send_game_message');
      // The same names are pinned on the SQL side in supabase/tests/database/game_chat.test.sql.
      expect(jsonDecode(sent.single.body), {'p_open_play_id': 'g1', 'p_body': 'hello team', 'p_client_id': 'client-1'});
      expect((message.id, message.seq, message.body), ('id-5', 5, 'hello team'));
      expect(message.senderName, isNull); // the server's answer carries no profile
    });

    for (final (code, kind, retryable) in [
      ('GC001', GameChatFailureKind.notInGame, false),
      ('23514', GameChatFailureKind.invalidMessage, false),
      ('XX000', GameChatFailureKind.unknown, true),
    ]) {
      test('maps $code to $kind, retryable: $retryable, without server text', () async {
        respond = (_) =>
            json({'code': code, 'message': 'secret internals', 'details': null, 'hint': null}, status: 400);

        await expectLater(
          repo.send('g1', 'hi', 'c1'),
          throwsA(
            isA<GameChatFailure>()
                .having((e) => e.kind, 'kind', kind)
                .having((e) => e.retryable, 'retryable', retryable)
                .having((e) => e.message, 'message', isNot(contains('secret'))),
          ),
        );
      });
    }
  });

  group('fetchDisplayName', () {
    test('reads one profile name, or null when there is none', () async {
      respond = (_) => json({'display_name': 'Dimas'});
      expect(await repo.fetchDisplayName('u2'), 'Dimas');
      expect(sent.single.url.path, '/rest/v1/profiles');
      expect(sent.single.url.queryParameters['id'], 'eq.u2');
    });
  });
}
