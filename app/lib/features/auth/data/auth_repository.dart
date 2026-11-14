import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';

/// A failure the UI can show as is: the message is already for the user.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => 'AuthFailure($message)';
}

/// Turns a server error into text for the user. Unknown errors get a generic
/// message on purpose: server text can reveal internals.
String authFailureMessage(AuthException e) {
  if (e is AuthRetryableFetchException) return 'Could not reach the server. Check your connection.';
  return switch (e.code) {
    'invalid_credentials' => 'Wrong email or password.',
    'user_already_exists' || 'email_exists' => 'This email is already registered. Try signing in.',
    'weak_password' => 'Password is too weak. Use at least 6 characters.',
    'email_not_confirmed' => 'Email not confirmed yet. Check your inbox.',
    'validation_failed' => 'Email or password is not valid.',
    'same_password' => 'Choose a password different from your current one.',
    'reauthentication_needed' => 'For your safety, sign in again, then change your password.',
    'over_request_rate_limit' || 'over_email_send_rate_limit' => 'Too many attempts. Try again in a moment.',
    _ => 'Something went wrong. Try again.',
  };
}

/// The only place that talks to Supabase Auth.
class AuthRepository {
  const AuthRepository(this._auth);

  final GoTrueClient _auth;

  Session? get currentSession => _auth.currentSession;

  /// The current session first, then every change (sign-in, sign-out, token refresh).
  Stream<Session?> sessionChanges() async* {
    yield _auth.currentSession;
    yield* _auth.onAuthStateChange.map((change) => change.session);
  }

  Future<void> signIn({required String email, required String password}) =>
      _guard(() => _auth.signInWithPassword(email: email, password: password));

  /// True when a session started. False means the user must confirm their
  /// email first (when the project requires confirmation).
  Future<bool> signUp({required String email, required String password}) =>
      _guard(() async => (await _auth.signUp(email: email, password: password)).session != null);

  Future<void> signOut() => _guard(_auth.signOut);

  /// Changes the password of the signed-in person. The session stays as it is.
  Future<void> changePassword(String newPassword) =>
      _guard(() => _auth.updateUser(UserAttributes(password: newPassword)));

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on AuthException catch (e) {
      throw AuthFailure(authFailureMessage(e));
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(supabaseClientProvider).auth),
);
