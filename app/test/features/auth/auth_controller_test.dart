import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:sportify/features/auth/state/auth_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../support/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = FakeAuthRepository();
    container = ProviderContainer(overrides: [authRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
  });

  AuthController controller() => container.read(authControllerProvider.notifier);
  AsyncValue<String?> state() => container.read(authControllerProvider);

  group('AuthController', () {
    test('starts idle with no message', () {
      expect(state().isLoading, isFalse);
      expect(state().hasError, isFalse);
      expect(state().value, isNull);
    });

    test('signIn passes the credentials to the repository', () async {
      await controller().signIn(email: 'a@b.co', password: 'secret1');
      expect(repo.calls, ['signIn a@b.co']);
      expect(state().hasError, isFalse);
    });

    test('signIn is loading until the repository answers', () async {
      repo.hold = Completer<void>();
      final pending = controller().signIn(email: 'a@b.co', password: 'secret1');
      await Future<void>.delayed(Duration.zero);
      expect(state().isLoading, isTrue);

      repo.hold!.complete();
      await pending;
      expect(state().isLoading, isFalse);
    });

    test('signIn failure keeps the user-facing message', () async {
      repo.error = const AuthFailure('Wrong email or password.');
      await controller().signIn(email: 'a@b.co', password: 'wrong');

      expect(state().hasError, isTrue);
      expect((state().error as AuthFailure).message, 'Wrong email or password.');
    });

    test('a later success clears the earlier error', () async {
      repo.error = const AuthFailure('x');
      await controller().signIn(email: 'a@b.co', password: 'wrong');
      expect(state().hasError, isTrue);

      repo.error = null;
      await controller().signIn(email: 'a@b.co', password: 'secret1');
      expect(state().hasError, isFalse);
    });

    test('signUp that starts a session has nothing to tell the user', () async {
      await controller().signUp(email: 'a@b.co', password: 'secret1');
      expect(repo.calls, ['signUp a@b.co']);
      expect(state().value, isNull);
    });

    test('signUp that needs email confirmation tells the user', () async {
      repo.signUpStartsSession = false;
      await controller().signUp(email: 'a@b.co', password: 'secret1');
      expect(state().value, contains('email'));
    });

    test('signOut calls the repository', () async {
      await controller().signOut();
      expect(repo.calls, ['signOut']);
    });
  });

  group('authFailureMessage', () {
    String message(AuthException e) => authFailureMessage(e);

    test('wrong credentials', () {
      expect(message(const AuthApiException('x', code: 'invalid_credentials')), contains('Wrong email'));
    });

    test('email already registered, from either code the server may use', () {
      expect(message(const AuthApiException('x', code: 'user_already_exists')), contains('already registered'));
      expect(message(const AuthApiException('x', code: 'email_exists')), contains('already registered'));
    });

    test('weak password', () {
      expect(message(const AuthApiException('x', code: 'weak_password')), contains('6 characters'));
    });

    test('the same password again', () {
      expect(message(const AuthApiException('x', code: 'same_password')), contains('different'));
    });

    test('an old session asks to sign in again', () {
      expect(message(const AuthApiException('x', code: 'reauthentication_needed')), contains('sign in again'));
    });

    test('rate limit', () {
      expect(message(const AuthApiException('x', code: 'over_request_rate_limit')), contains('Too many'));
    });

    test('no connection', () {
      expect(message(AuthRetryableFetchException()), contains('reach the server'));
    });

    test('unknown errors never leak the server text', () {
      final text = message(const AuthApiException('internal secret detail', code: 'something_new'));
      expect(text, isNot(contains('secret')));
      expect(text, contains('Try again'));
    });
  });
}
