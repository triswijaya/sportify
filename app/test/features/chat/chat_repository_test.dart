import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/chat/data/chat_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs the real [ChatRepository] against a fake HTTP layer, so the requests it
/// builds and the answers it reads can be checked without a server.
void main() {
  // The caller is "bbbb..."; the other person "aaaa..." has the smaller id, so the
  // conversation is stored as (aaaa, bbbb), as in the database.
  const me = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
  const other = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

  late List<http.Request> sent;
  late http.Response Function(http.Request) respond;
  late ChatRepository repo;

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
    repo = ChatRepository(client, myId: () => me);
  });

  http.Response json(Object body, {int status = 200}) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  Map<String, dynamic> row(int seq, String body, {String sender = other, String client = 'c1'}) => {
        'id': 'id-$seq',
        'seq': seq,
        'user_low': other,
        'user_high': me,
        'sender_id': sender,
        'body': body,
        'client_id': client,
        'created_at': '2026-11-10T09:00:00+00:00',
      };

  group('fetchConversations', () {
    test('calls my_conversations and reads each match with its latest message', () async {
      respond = (_) => json([
            {
              'other_id': other,
              'username': 'dev_rani',
              'display_name': 'Rani',
              'matched_at': '2026-11-10T08:00:00+00:00',
              'last_body': 'See you Saturday',
              'last_at': '2026-11-10T09:30:00+00:00',
              'last_sender': me,
            },
            {
              'other_id': 'cccccccc-cccc-cccc-cccc-cccccccccccc',
              'username': 'dev_bayu',
              'display_name': 'Bayu',
              'matched_at': '2026-11-09T08:00:00+00:00',
              'last_body': null,
              'last_at': null,
              'last_sender': null,
            },
          ]);
      final list = await repo.fetchConversations();

      expect(sent.single.url.path, '/rest/v1/rpc/my_conversations');
      expect(list.first.displayName, 'Rani');
      expect(list.first.lastBody, 'See you Saturday');
      expect(list.first.lastSenderId, me);
      expect(list.last.lastBody, isNull);
      expect(list.last.lastAt, isNull);
    });
  });

  group('fetchMessages', () {
    test('reads the latest messages of the pair, oldest first', () async {
      // The database returns newest first (to take the latest page); the app shows oldest first.
      respond = (_) => json([row(2, 'second'), row(1, 'first')]);
      final messages = await repo.fetchMessages(other);

      final query = sent.single.url.queryParameters;
      expect(sent.single.url.path, '/rest/v1/messages');
      expect(query['user_low'], 'eq.$other'); // the smaller id first, whoever is asking
      expect(query['user_high'], 'eq.$me');
      expect(query['order'], startsWith('seq.desc'));
      expect(query['limit'], '200');
      expect(messages.map((m) => m.body), ['first', 'second']);
    });

    test('the latest page has no lower bound', () async {
      await repo.fetchMessages(other);

      expect(sent.single.url.queryParameters.containsKey('seq'), isFalse);
    });

    test('an older page asks for the messages before a seq, still newest first and one page long', () async {
      respond = (_) => json([row(41, 'b'), row(40, 'a')]);
      final messages = await repo.fetchMessages(other, beforeSeq: 42);

      final query = sent.single.url.queryParameters;
      expect(query['seq'], 'lt.42');
      expect(query['order'], startsWith('seq.desc'));
      expect(query['limit'], '${ChatRepository.pageSize}');
      expect(messages.map((m) => m.seq), [40, 41]);
    });

    test('the pair is the same when the other person has the larger id', () async {
      final low = ChatRepository(
        SupabaseClient('http://127.0.0.1:54321', 'k', httpClient: MockClient((r) async {
          sent.add(r);
          return http.Response('[]', 200, headers: {'content-type': 'application/json'}, request: r);
        })),
        myId: () => other,
      );
      await low.fetchMessages(me);

      expect(sent.single.url.queryParameters['user_low'], 'eq.$other');
      expect(sent.single.url.queryParameters['user_high'], 'eq.$me');
    });

    test('reads a message with its sender and client id', () async {
      respond = (_) => json([row(7, 'hello', client: 'client-7')]);
      final message = (await repo.fetchMessages(other)).single;

      expect(message.id, 'id-7');
      expect(message.seq, 7);
      expect(message.senderId, other);
      expect(message.clientId, 'client-7');
      expect(message.createdAt, DateTime.utc(2026, 11, 10, 9));
    });
  });

  group('send', () {
    test('sends the argument names the database function declares', () async {
      respond = (_) => json(row(5, 'Hi'));
      final message = await repo.send(other, 'Hi', 'client-5');

      expect(sent.single.method, 'POST');
      expect(sent.single.url.path, '/rest/v1/rpc/send_message');
      // The same names are pinned on the SQL side in supabase/tests/database/chat.test.sql.
      expect(jsonDecode(sent.single.body), {'p_to': other, 'p_body': 'Hi', 'p_client_id': 'client-5'});
      expect(message.body, 'Hi');
      expect(message.id, 'id-5');
    });

    test('turns a database error code into a failure the screen can show', () async {
      respond = (_) => json({'code': 'CH001', 'message': 'you can only message someone you matched with', 'details': null, 'hint': null}, status: 400);

      await expectLater(
        repo.send(other, 'Hi', 'c'),
        throwsA(isA<ChatFailure>().having((f) => f.kind, 'kind', ChatFailureKind.notMatched)),
      );
    });

    test('maps the other codes, and never shows server text for unknown ones', () {
      ChatFailure map(String code) => chatFailureFrom(PostgrestException(message: 'internal detail', code: code));

      expect(map('23514').kind, ChatFailureKind.invalidMessage);
      expect(map('XX000').kind, ChatFailureKind.unknown);
      expect(map('XX000').message, isNot(contains('internal')));
      expect(map('CH001').retryable, isFalse);
      expect(map('23514').retryable, isFalse);
      expect(map('XX000').retryable, isTrue);
    });
  });
}
