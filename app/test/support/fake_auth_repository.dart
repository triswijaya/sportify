import 'dart:async';

import 'package:sportify/features/auth/data/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stands in for [AuthRepository] so tests never touch the network.
class FakeAuthRepository implements AuthRepository {
  /// Thrown by every call when set.
  Object? error;

  /// What [signUp] reports: true = a session started, false = email must be confirmed first.
  bool signUpStartsSession = true;

  /// When set, every call waits for it (to observe the loading state).
  Completer<void>? hold;

  /// One entry per call, in order, for example `signIn a@b.co`.
  final calls = <String>[];

  Future<void> _run(String call) async {
    calls.add(call);
    await hold?.future;
    if (error != null) throw error!;
  }

  @override
  Future<void> signIn({required String email, required String password}) => _run('signIn $email');

  @override
  Future<bool> signUp({required String email, required String password}) async {
    await _run('signUp $email');
    return signUpStartsSession;
  }

  @override
  Future<void> signOut() => _run('signOut');

  @override
  Future<void> changePassword(String newPassword) => _run('changePassword $newPassword');

  @override
  Session? get currentSession => null;

  @override
  Stream<Session?> sessionChanges() => const Stream.empty();
}
