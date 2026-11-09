import 'package:sportify/features/profile/data/models.dart';
import 'package:sportify/features/profile/data/profile_repository.dart';

/// One call to [FakeProfileRepository.completeOnboarding], for assertions.
typedef OnboardingCall = ({
  String username,
  String displayName,
  String? bio,
  List<SportPick> picks,
  Set<PlayGoal> goals,
});

/// Stands in for [ProfileRepository] so tests never touch the network.
class FakeProfileRepository implements ProfileRepository {
  FakeProfileRepository({this.profile, List<Sport>? sports}) : sports = sports ?? defaultSports;

  static const defaultSports = [
    Sport(slug: 'badminton', name: 'Badminton'),
    Sport(slug: 'football', name: 'Football'),
    Sport(slug: 'running', name: 'Running'),
    Sport(slug: 'tennis', name: 'Tennis'),
  ];

  /// The signed-in user's profile, or null when onboarding is not done.
  Profile? profile;
  List<Sport> sports;
  final takenUsernames = <String>{};

  /// Thrown by [completeOnboarding] when set.
  Object? onboardingError;

  /// Thrown by [fetchProfile] when set.
  Object? fetchError;

  final onboardingCalls = <OnboardingCall>[];

  @override
  Future<Profile?> fetchProfile(String userId) async {
    if (fetchError != null) throw fetchError!;
    return profile;
  }

  @override
  Future<List<Sport>> fetchSports() async => sports;

  @override
  Future<bool> isUsernameTaken(String username) async => takenUsernames.contains(username);

  @override
  Future<void> completeOnboarding({
    required String username,
    required String displayName,
    required String? bio,
    required List<SportPick> picks,
    required Set<PlayGoal> goals,
  }) async {
    onboardingCalls.add((username: username, displayName: displayName, bio: bio, picks: picks, goals: goals));
    if (onboardingError != null) throw onboardingError!;
    profile = Profile(id: 'user-1', username: username, displayName: displayName, bio: bio);
  }
}
