import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import 'venue.dart';

/// The only place that reads venues.
class VenueRepository {
  const VenueRepository(this._client);

  final SupabaseClient _client;

  /// All venues, in the order they are meant to be shown.
  Future<List<Venue>> fetchVenues() async {
    // ascending: true is required; the Dart client sorts descending by default.
    final rows = await _client
        .from('venues')
        .select('slug, name, address, city, area, description, opens_at, closes_at, rating, review_count, amenities')
        .order('sort_order', ascending: true);
    return rows.map(Venue.fromJson).toList();
  }
}

final venueRepositoryProvider = Provider<VenueRepository>((ref) => VenueRepository(ref.watch(supabaseClientProvider)));
