import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/profile/data/account_repository.dart';

/// Runs the real [AccountRepository] against a fake HTTP layer, so the request it builds
/// (URL, headers) and how it reads each answer can be checked without a server.
void main() {
  late List<http.Request> sent;
  late Future<http.Response> Function(http.Request) respond;
  String? token;

  AccountRepository build() => AccountRepository(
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
    respond = (_) async => http.Response('{"deleted":true}', 200);
  });

  test('sends a POST to the function with my token, and no body naming anyone', () async {
    await build().deleteAccount();

    final request = sent.single;
    expect(request.method, 'POST');
    expect(request.url.toString(), 'http://127.0.0.1:54321/functions/v1/delete-account');
    expect(request.headers['Authorization'], 'Bearer my-jwt');
    expect(request.headers['apikey'], 'sb_publishable_test');
    expect(request.body, isEmpty); // who to delete comes from the token, never from the app
  });

  test('without a session nothing is sent', () async {
    token = null;

    await expectLater(
      build().deleteAccount(),
      throwsA(isA<AccountFailure>().having((e) => e.kind, 'kind', AccountFailureKind.unauthorized)),
    );
    expect(sent, isEmpty);
  });

  test('a refused token asks me to sign in again', () async {
    respond = (_) async => http.Response('{"error":"unauthorized"}', 401);

    await expectLater(
      build().deleteAccount(),
      throwsA(
        isA<AccountFailure>()
            .having((e) => e.kind, 'kind', AccountFailureKind.unauthorized)
            .having((e) => e.message, 'message', contains('Sign in again')),
      ),
    );
  });

  for (final status in [405, 500, 503]) {
    test('status $status is a failure that says nothing about the server', () async {
      respond = (_) async => http.Response('{"error":"secret internal detail"}', status);

      await expectLater(
        build().deleteAccount(),
        throwsA(
          isA<AccountFailure>()
              .having((e) => e.kind, 'kind', AccountFailureKind.unknown)
              .having((e) => e.message, 'message', allOf(contains('delete'), isNot(contains('secret')))),
        ),
      );
    });
  }

  test('a dropped connection says to check it', () async {
    respond = (_) async => throw http.ClientException('connection refused');

    await expectLater(
      build().deleteAccount(),
      throwsA(isA<AccountFailure>().having((e) => e.kind, 'kind', AccountFailureKind.network)),
    );
  });

  test('a request that takes too long is a connection problem too', () async {
    respond = (_) async => throw TimeoutException('slow');

    await expectLater(
      build().deleteAccount(),
      throwsA(isA<AccountFailure>().having((e) => e.kind, 'kind', AccountFailureKind.network)),
    );
  });
}
