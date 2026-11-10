import '../../profile/data/models.dart';

/// The names match the database enum `swipe_choice`.
enum SwipeChoice { like, pass }

class CandidateSport {
  const CandidateSport({required this.slug, required this.name, required this.level});

  final String slug;
  final String name;
  final SkillLevel level;
}

/// Someone to swipe on: public profile data and how well they fit the viewer.
class Candidate {
  const Candidate({
    required this.id,
    required this.username,
    required this.displayName,
    required this.bio,
    required this.goals,
    required this.sports,
    required this.score,
  });

  /// One row of `swipe_candidates`. Values the app does not know yet (a goal or
  /// level added to the database later) are left out instead of breaking the deck.
  factory Candidate.fromJson(Map<String, dynamic> json) {
    final levels = SkillLevel.values.asNameMap();
    return Candidate(
      id: json['id'] as String,
      username: json['username'] as String,
      displayName: json['display_name'] as String,
      bio: json['bio'] as String?,
      goals: [
        for (final wire in json['goals'] as List<dynamic>) ?PlayGoal.fromWire(wire as String),
      ],
      sports: [
        for (final s in json['sports'] as List<dynamic>)
          if (levels[(s as Map<String, dynamic>)['level']] case final level?)
            CandidateSport(slug: s['sport'] as String, name: s['name'] as String, level: level),
      ],
      score: json['score'] as int,
    );
  }

  final String id;
  final String username;
  final String displayName;
  final String? bio;
  final List<PlayGoal> goals;
  final List<CandidateSport> sports;

  /// 0 to 100, how well they fit: shared sports and close levels.
  final int score;
}
