import 'package:flutter/material.dart';

/// The app maps a sport's stable slug to an icon; the name comes from the database.
IconData sportIcon(String slug) => switch (slug) {
  'badminton' || 'tennis' || 'padel' || 'table_tennis' => Icons.sports_tennis,
  'football' => Icons.sports_soccer,
  'running' => Icons.directions_run,
  'basketball' => Icons.sports_basketball,
  'golf' => Icons.sports_golf,
  'gym' => Icons.fitness_center,
  'yoga_pilates' => Icons.self_improvement,
  'swimming' => Icons.pool,
  'cycling' => Icons.directions_bike,
  _ => Icons.sports,
};
