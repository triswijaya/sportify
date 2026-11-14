import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/venue.dart';
import '../data/venue_repository.dart';

/// The venues to show. Refreshed by invalidating it.
final venuesProvider = FutureProvider<List<Venue>>(
  (ref) => ref.watch(venueRepositoryProvider).fetchVenues(),
  // A failure shows a retry button instead of retrying behind the person's back.
  retry: (_, _) => null,
);
