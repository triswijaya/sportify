import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/auth_repository.dart';

/// The signed-in session, or null when signed out. The whole app follows this.
final sessionProvider = StreamProvider<Session?>(
  (ref) => ref.watch(authRepositoryProvider).sessionChanges(),
);

/// The id of the signed-in user, or null when signed out. It does not change on a
/// token refresh.
final currentUserIdProvider = Provider<String?>(
  (ref) => ref.watch(sessionProvider.select((s) => s.value?.user.id)),
);

/// Work other features need done while the person is still signed in, because it needs their session
/// (for example forgetting this device for notifications). Run just before the session ends. A hook
/// that fails is skipped: it must never keep someone from signing out.
class SignOutHooks {
  final _hooks = <Future<void> Function()>[];

  void add(Future<void> Function() hook) => _hooks.add(hook);

  void remove(Future<void> Function() hook) => _hooks.remove(hook);

  Future<void> run() async {
    for (final hook in [..._hooks]) {
      try {
        await hook();
      } catch (_) {}
    }
  }
}

final signOutHooksProvider = Provider<SignOutHooks>((ref) => SignOutHooks());

/// Sign-in, sign-up and sign-out for the auth screens.
///
/// State: loading while a request runs, an error ([AuthFailure]) when it
/// failed, otherwise data holding a message to show (null when there is none).
class AuthController extends AsyncNotifier<String?> {
  // Synchronous on purpose: an async build would start in the loading state and
  // overwrite a request that began before it finished.
  @override
  String? build() => null;

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> signIn({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await _repo.signIn(email: email, password: password);
      return null;
    });
  }

  Future<void> signUp({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final signedIn = await _repo.signUp(email: email, password: password);
      return signedIn ? null : 'We sent you a confirmation email. Open it to continue.';
    });
  }

  Future<void> signOut() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await ref.read(signOutHooksProvider).run();
      await _repo.signOut();
      return null;
    });
  }

  /// Forget an old error or message, for example when switching between sign-in and sign-up.
  void clear() => state = const AsyncData(null);
}

final authControllerProvider = AsyncNotifierProvider<AuthController, String?>(AuthController.new);
