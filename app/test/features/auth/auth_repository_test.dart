import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps what Supabase stores during sign-up (the PKCE verifier) in memory, as the app does on the phone.
class _MemoryStorage extends GotrueAsyncStorage {
  final _data = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _data[key];

  @override
  Future<void> removeItem({required String key}) async => _data.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async => _data[key] = value;
}

/// Runs the real [AuthRepository] and Supabase's auth client against a fake HTTP layer, so what is
/// sent (path, method, credentials) and how each answer becomes a message can be checked without a server.
void main() {
  late List<http.Request> sent;
  late http.Response Function(http.Request) respond;
  late GoTrueClient auth;
  late AuthRepository repo;

  http.Response json(Object body, {int status = 200}) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json'});

  Map<String, dynamic> user({String email = 'tris@sportify.test'}) => {
    'id': 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
    'aud': 'authenticated',
    'email': email,
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
    'created_at': '2026-11-10T09:00:00Z',
  };

  Map<String, dynamic> session() => {
    'access_token': 'access-1',
    'refresh_token': 'refresh-1',
    'token_type': 'bearer',
    'expires_in': 3600,
    'user': user(),
  };

  http.Response error(int status, String code, [String message = 'server text that must not reach the user']) =>
      json({'code': status, 'error_code': code, 'msg': message}, status: status);

  setUp(() {
    sent = [];
    respond = (_) => json(session());
    final client = SupabaseClient(
      'http://127.0.0.1:54321',
      'sb_publishable_test',
      authOptions: AuthClientOptions(pkceAsyncStorage: _MemoryStorage()),
      httpClient: MockClient((request) async {
        sent.add(request);
        final reply = respond(request);
        return http.Response(reply.body, reply.statusCode, headers: reply.headers, request: request);
      }),
    );
    auth = client.auth;
    repo = AuthRepository(auth);
  });

  Map<String, dynamic> body(http.Request r) => jsonDecode(r.body) as Map<String, dynamic>;

  group('signIn', () {
    test('posts the email and password to the password grant, and starts a session', () async {
      await repo.signIn(email: 'tris@sportify.test', password: 'secret-123');

      final request = sent.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/auth/v1/token');
      expect(request.url.queryParameters['grant_type'], 'password');
      expect(request.headers['apikey'], 'sb_publishable_test');
      expect(body(request), containsPair('email', 'tris@sportify.test'));
      expect(body(request), containsPair('password', 'secret-123'));
      expect(repo.currentSession?.accessToken, 'access-1');
    });

    test('wrong credentials say so and start no session', () async {
      respond = (_) => error(400, 'invalid_credentials');

      await expectLater(
        repo.signIn(email: 'tris@sportify.test', password: 'wrong'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', 'Wrong email or password.')),
      );
      expect(repo.currentSession, isNull);
    });
  });

  group('signUp', () {
    test('is true when a session started', () async {
      expect(await repo.signUp(email: 'new@sportify.test', password: 'secret-123'), isTrue);
      expect(sent.single.url.path, '/auth/v1/signup');
      expect(repo.currentSession, isNotNull);
    });

    test('is false when the email must be confirmed first (no session yet)', () async {
      respond = (_) => json(user(email: 'new@sportify.test'));

      expect(await repo.signUp(email: 'new@sportify.test', password: 'secret-123'), isFalse);
      expect(repo.currentSession, isNull);
    });

    test('a registered email points to signing in', () async {
      respond = (_) => error(422, 'user_already_exists');

      await expectLater(
        repo.signUp(email: 'tris@sportify.test', password: 'secret-123'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('already registered'))),
      );
    });
  });

  group('signOut', () {
    test('ends the session on the server and on the device', () async {
      await repo.signIn(email: 'tris@sportify.test', password: 'secret-123');
      sent.clear();
      respond = (_) => http.Response('', 204);

      await repo.signOut();

      expect(sent.single.url.path, '/auth/v1/logout');
      expect(sent.single.headers['Authorization'], 'Bearer access-1');
      expect(repo.currentSession, isNull);
    });
  });

  group('changePassword', () {
    test('sends the new password with my token, and keeps the session', () async {
      await repo.signIn(email: 'tris@sportify.test', password: 'secret-123');
      sent.clear();
      respond = (_) => json(user());

      await repo.changePassword('new-secret-456');

      final request = sent.single;
      expect(request.method, 'PUT');
      expect(request.url.path, '/auth/v1/user');
      expect(request.headers['Authorization'], 'Bearer access-1');
      expect(body(request), {'password': 'new-secret-456'});
      expect(repo.currentSession, isNotNull);
    });

    test('the same password is refused with its own message', () async {
      await repo.signIn(email: 'tris@sportify.test', password: 'secret-123');
      respond = (_) => error(422, 'same_password');

      await expectLater(
        repo.changePassword('secret-123'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('different'))),
      );
    });
  });

  group('sessionChanges', () {
    test('starts with the current session, then follows sign-in and sign-out', () async {
      final seen = <String?>[];
      final sub = repo.sessionChanges().listen((s) => seen.add(s?.accessToken));
      addTearDown(sub.cancel);

      await pumpEventQueue();
      await repo.signIn(email: 'tris@sportify.test', password: 'secret-123');
      respond = (_) => http.Response('', 204);
      await repo.signOut();
      await pumpEventQueue();

      expect(seen.first, isNull); // signed out at the start
      expect(seen, contains('access-1'));
      expect(seen.last, isNull);
    });
  });

  group('errors become messages for the person', () {
    AuthFailure? failureOf(AuthException e) => AuthFailure(authFailureMessage(e));

    test('every known code has its own text', () {
      const codes = {
        'invalid_credentials': 'Wrong email or password.',
        'weak_password': 'Password is too weak. Use at least 6 characters.',
        'email_not_confirmed': 'Email not confirmed yet. Check your inbox.',
        'validation_failed': 'Email or password is not valid.',
        'reauthentication_needed': 'For your safety, sign in again, then change your password.',
        'over_request_rate_limit': 'Too many attempts. Try again in a moment.',
        'over_email_send_rate_limit': 'Too many attempts. Try again in a moment.',
        'email_exists': 'This email is already registered. Try signing in.',
      };
      codes.forEach((code, text) {
        expect(failureOf(AuthApiException('x', statusCode: '400', code: code))!.message, text, reason: code);
      });
    });

    test('an unknown code gets a generic message, never the server text', () async {
      respond = (_) => error(400, 'database_exploded', 'relation "auth.users" does not exist');

      await expectLater(
        repo.signIn(email: 'a@b.test', password: 'secret-123'),
        throwsA(
          isA<AuthFailure>()
              .having((e) => e.message, 'message', 'Something went wrong. Try again.')
              .having((e) => e.message, 'no leak', isNot(contains('auth.users'))),
        ),
      );
    });

    test('a server error (5xx) is treated as the server being out of reach', () async {
      respond = (_) => error(503, 'unexpected_failure', 'upstream connect error');

      await expectLater(
        repo.signIn(email: 'a@b.test', password: 'secret-123'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('Could not reach the server'))),
      );
    });

    test('no connection says so', () async {
      final offline = AuthRepository(
        SupabaseClient(
          'http://127.0.0.1:54321',
          'k',
          httpClient: MockClient((_) async => throw http.ClientException('connection refused')),
        ).auth,
      );

      await expectLater(
        offline.signIn(email: 'a@b.test', password: 'secret-123'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message', contains('Could not reach the server'))),
      );
    });
  });
}
