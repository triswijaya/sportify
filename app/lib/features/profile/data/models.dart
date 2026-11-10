/// Skill scale; the names match the database enum `skill_level`.
enum SkillLevel { beginner, intermediate, advanced, pro }

/// Why someone plays. `wire` is the database enum value, `label` is shown to the user.
enum PlayGoal {
  justForFun('just_for_fun', 'Just For Fun'),
  getFitter('get_fitter', 'Get Fitter'),
  trainSeriously('train_seriously', 'Train Seriously'),
  meetNewPeople('meet_new_people', 'Meet New People'),
  joinGamesInstantly('join_games_instantly', 'Join Games Instantly'),
  hostGames('host_games', 'Host Games'),
  stayActive('stay_active', 'Stay Active'),
  findPracticePartner('find_practice_partner', 'Find Practice Partner'),
  discoverCourts('discover_courts', 'Discover Courts'),
  others('others', 'Others');

  const PlayGoal(this.wire, this.label);

  final String wire;
  final String label;

  /// Null for a value the app does not know yet (the database may be newer than the app).
  static PlayGoal? fromWire(String wire) {
    for (final goal in values) {
      if (goal.wire == wire) return goal;
    }
    return null;
  }
}

extension SkillLevelLabel on SkillLevel {
  /// The names shown to people; the middle two follow the setup screens.
  String get label => switch (this) {
        SkillLevel.beginner => 'Beginner',
        SkillLevel.intermediate => 'Casual',
        SkillLevel.advanced => 'Competitive',
        SkillLevel.pro => 'Pro',
      };
}

class Sport {
  const Sport({required this.slug, required this.name});

  factory Sport.fromJson(Map<String, dynamic> json) =>
      Sport(slug: json['slug'] as String, name: json['name'] as String);

  /// Stable key; the app maps it to an icon.
  final String slug;
  final String name;
}

/// A sport the user chose, with their level in it.
class SportPick {
  const SportPick(this.slug, this.level);

  final String slug;
  final SkillLevel level;

  SportPick withLevel(SkillLevel level) => SportPick(slug, level);

  Map<String, String> toJson() => {'sport': slug, 'level': level.name};
}

/// The signed-in user's profile. It existing means onboarding is finished.
class Profile {
  const Profile({
    required this.id,
    required this.username,
    required this.displayName,
    this.bio,
    this.goals = const {},
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as String,
        username: json['username'] as String,
        displayName: json['display_name'] as String,
        bio: json['bio'] as String?,
        // A goal this app version does not know yet is left out instead of failing the whole profile.
        goals: {
          for (final wire in (json['goals'] as List<dynamic>? ?? const []))
            ?PlayGoal.fromWire(wire as String),
        },
      );

  final String id;
  final String username;
  final String displayName;
  final String? bio;
  final Set<PlayGoal> goals;
}
