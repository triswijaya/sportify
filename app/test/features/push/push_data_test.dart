import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/push/data/device_repository.dart';
import 'package:sportify/features/push/data/push_notifier.dart';
import 'package:sportify/features/push/data/push_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('parsePushData', () {
    test('a game message opens that game\'s chat', () {
      final target = parsePushData({'type': 'game_message', 'game_id': 'g1'});
      expect(target, isA<GameChatTarget>().having((t) => t.gameId, 'gameId', 'g1'));
    });

    test('a direct message opens the chat with whoever wrote it', () {
      final target = parsePushData({'type': 'direct_message', 'sender_id': 'u1'});
      expect(target, isA<DirectChatTarget>().having((t) => t.otherId, 'otherId', 'u1'));
    });

    test('anything else is ignored instead of crashing', () {
      expect(parsePushData({}), isNull);
      expect(parsePushData({'type': 'something_new'}), isNull);
      expect(parsePushData({'type': 'game_message'}), isNull); // no game to open
      expect(parsePushData({'type': 'direct_message', 'sender_id': 42}), isNull);
    });
  });

  group('DeviceRepository', () {
    late List<http.Request> sent;
    late DeviceRepository repo;

    setUp(() {
      sent = [];
      final client = SupabaseClient(
        'http://127.0.0.1:54321',
        'sb_publishable_test',
        httpClient: MockClient((request) async {
          sent.add(request);
          return http.Response('', 204, request: request);
        }),
      );
      repo = DeviceRepository(client);
    });

    test('register calls register_device_token with the argument names the function declares', () async {
      await repo.register('token-1234567890123456', 'android');

      expect(sent.single.url.path, '/rest/v1/rpc/register_device_token');
      // The same names are pinned on the SQL side in supabase/tests/database/device_tokens.test.sql.
      expect(jsonDecode(sent.single.body), {'p_token': 'token-1234567890123456', 'p_platform': 'android'});
    });

    test('unregister calls unregister_device_token', () async {
      await repo.unregister('token-1234567890123456');

      expect(sent.single.url.path, '/rest/v1/rpc/unregister_device_token');
      expect(jsonDecode(sent.single.body), {'p_token': 'token-1234567890123456'});
    });

    test('the platform name is what the database accepts', () {
      expect(platformName(TargetPlatform.android), 'android');
      expect(platformName(TargetPlatform.iOS), 'ios');
    });
  });

  group('PushNotifier', () {
    late List<http.Request> sent;
    late Future<http.Response> Function(http.Request) respond;
    String? token;

    PushNotifier build() => PushNotifier(
      client: MockClient((request) {
        sent.add(request);
        return respond(request);
      }),
      baseUrl: 'http://127.0.0.1:54321',
      publishableKey: 'sb_publishable_test',
      accessToken: () => token,
    );

    setUp(() {
      sent = [];
      token = 'my-jwt';
      respond = (_) async => http.Response('{"sent":2}', 200);
    });

    test('asks the function to push one stored message, with my token', () async {
      expect(await build().notify(PushKind.gameMessage, 'm1'), isTrue);

      final request = sent.single;
      expect(request.method, 'POST');
      expect(request.url.toString(), 'http://127.0.0.1:54321/functions/v1/send-push');
      expect(request.headers['Authorization'], 'Bearer my-jwt');
      expect(request.headers['apikey'], 'sb_publishable_test');
      expect(jsonDecode(request.body), {'kind': 'game_message', 'message_id': 'm1'});
    });

    test('a direct message is named as one', () async {
      await build().notify(PushKind.directMessage, 'm2');
      expect(jsonDecode(sent.single.body), {'kind': 'direct_message', 'message_id': 'm2'});
    });

    test('without a session nothing is sent', () async {
      token = null;
      expect(await build().notify(PushKind.gameMessage, 'm1'), isFalse);
      expect(sent, isEmpty);
    });

    test('a failure never reaches the caller: the message is sent either way', () async {
      for (final reply in [
        () async => http.Response('{"error":"push_failed"}', 500),
        () async => throw http.ClientException('connection refused'),
        () async => throw StateError('anything'),
      ]) {
        respond = (_) => reply();
        expect(await build().notify(PushKind.gameMessage, 'm1'), isFalse);
      }
    });
  });
}
