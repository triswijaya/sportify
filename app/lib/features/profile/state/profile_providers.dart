import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../data/account_repository.dart';
import '../data/models.dart';
import '../data/profile_repository.dart';

// Riverpod retries a failed provider on its own, with growing delays, and shows
// a spinner meanwhile. These screens have their own "Try again" button, so the
// error must show at once.
Duration? _noRetry(int retryCount, Object error) => null;

/// The signed-in user's profile, or null when onboarding is not finished (or
/// nobody is signed in). It reloads when a different user signs in, but not on
/// token refreshes, because it watches only the user id.
final myProfileProvider = FutureProvider<Profile?>(
  (ref) async {
    final userId = ref.watch(sessionProvider.select((s) => s.value?.user.id));
    if (userId == null) return null;
    return ref.watch(profileRepositoryProvider).fetchProfile(userId);
  },
  retry: _noRetry,
);

/// Active sports, in catalog order.
final sportsProvider = FutureProvider<List<Sport>>(
  (ref) => ref.watch(profileRepositoryProvider).fetchSports(),
  retry: _noRetry,
);

/// My sports with my level in each. Refreshed by invalidating it.
final mySportsProvider = FutureProvider<List<SportPick>>(
  (ref) async {
    final userId = ref.watch(sessionProvider.select((s) => s.value?.user.id));
    if (userId == null) return const [];
    return ref.watch(profileRepositoryProvider).fetchMySports(userId);
  },
  retry: _noRetry,
);

/// Saves my name and bio, then reloads my profile. Returns null on success, otherwise the
/// text to show on the form.
Future<String?> saveProfile(WidgetRef ref, {required String displayName, required String? bio}) async {
  final userId = ref.read(currentUserIdProvider);
  if (userId == null) return "Couldn't save. Check your connection.";
  try {
    await ref.read(profileRepositoryProvider).updateProfile(userId, displayName: displayName, bio: bio);
  } on ProfileFailure catch (failure) {
    return failure.message;
  } catch (_) {
    return "Couldn't save. Check your connection.";
  }
  ref.invalidate(myProfileProvider);
  return null;
}

/// Deletes my account for good. Returns null on success, otherwise the text to show. It does
/// not sign out: the caller closes its dialog first, then signs out.
Future<String?> deleteMyAccount(WidgetRef ref) async {
  try {
    await ref.read(accountRepositoryProvider).deleteAccount();
  } on AccountFailure catch (failure) {
    return failure.message;
  } catch (_) {
    return "Couldn't delete your account. Try again.";
  }
  return null;
}
