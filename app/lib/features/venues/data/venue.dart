/// A place to play, as the dashboard shows it.
class Venue {
  const Venue({
    required this.slug,
    required this.name,
    required this.address,
    required this.city,
    required this.area,
    required this.description,
    required this.opensAt,
    required this.closesAt,
    required this.rating,
    required this.reviewCount,
    required this.amenities,
  });

  factory Venue.fromJson(Map<String, dynamic> json) => Venue(
    slug: json['slug'] as String,
    name: json['name'] as String,
    address: json['address'] as String,
    city: json['city'] as String,
    area: json['area'] as String,
    description: json['description'] as String,
    opensAt: _clock(json['opens_at'] as String),
    closesAt: _clock(json['closes_at'] as String),
    rating: (json['rating'] as num).toDouble(),
    reviewCount: (json['review_count'] as num).toInt(),
    // An amenity this app version does not know is kept; the screen decides what to show.
    amenities: [for (final a in json['amenities'] as List) a as String],
  );

  final String slug;
  final String name;
  final String address;
  final String city;

  /// The neighbourhood, for a short tag.
  final String area;
  final String description;

  /// "07:00": the database sends seconds too, which nobody needs.
  final String opensAt;
  final String closesAt;
  final double rating;
  final int reviewCount;
  final List<String> amenities;

  String get hours => '$opensAt - $closesAt';

  /// The photo bundled with the app, named after the slug.
  String get imageAsset => 'assets/images/venues/$slug.jpg';

  static String _clock(String time) => time.length >= 5 ? time.substring(0, 5) : time;
}
