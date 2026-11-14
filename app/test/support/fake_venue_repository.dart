import 'package:sportify/features/venues/data/venue.dart';
import 'package:sportify/features/venues/data/venue_repository.dart';

Venue venue(String slug, {String? name, String area = 'Downtown', double rating = 4.8, int reviews = 4}) => Venue(
  slug: slug,
  name: name ?? 'Venue $slug',
  address: 'Jl. Sudirman No. 12',
  city: 'Jakarta',
  area: area,
  description: 'Outdoor fields.',
  opensAt: '07:00',
  closesAt: '22:00',
  rating: rating,
  reviewCount: reviews,
  amenities: const ['fields', 'lights'],
);

/// Stands in for [VenueRepository] so tests never touch the network.
class FakeVenueRepository implements VenueRepository {
  FakeVenueRepository({this.venues = const []});

  List<Venue> venues;

  /// Thrown by [fetchVenues] when set.
  Object? error;

  int fetches = 0;

  @override
  Future<List<Venue>> fetchVenues() async {
    fetches++;
    if (error != null) throw error!;
    return venues;
  }
}
