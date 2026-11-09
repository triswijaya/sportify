import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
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
