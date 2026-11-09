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
  if (e is AuthRetryableFetchException) return 'Tidak bisa terhubung ke server. Periksa koneksimu.';
  return switch (e.code) {
    'invalid_credentials' => 'Email atau password salah.',
    'user_already_exists' || 'email_exists' => 'Email ini sudah terdaftar. Coba masuk.',
    'weak_password' => 'Password terlalu lemah. Pakai minimal 6 karakter.',
    'email_not_confirmed' => 'Email belum dikonfirmasi. Cek kotak masukmu.',
    'validation_failed' => 'Email atau password tidak valid.',
    'over_request_rate_limit' || 'over_email_send_rate_limit' => 'Terlalu banyak percobaan. Coba lagi sebentar.',
    _ => 'Terjadi kesalahan. Coba lagi.',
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
