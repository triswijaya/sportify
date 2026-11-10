import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase.dart';
import 'models.dart';

enum ProfileFailureKind { usernameTaken, invalidProfile, invalidSports, noGoals, alreadyOnboarded, unknown }

/// A failure the UI can show as is: the message is already for the user.
class ProfileFailure implements Exception {
  const ProfileFailure(this.kind, this.message);

  final ProfileFailureKind kind;
  final String message;

  @override
  String toString() => 'ProfileFailure($kind)';
}

/// Maps the database error codes of `complete_onboarding` (see
/// supabase/migrations/..._onboarding.sql). Unknown codes get a generic message
/// on purpose: server text can reveal internals.
ProfileFailure profileFailureFrom(PostgrestException e) => switch (e.code) {
      'ON001' => const ProfileFailure(ProfileFailureKind.alreadyOnboarded, 'Your profile is already set up.'),
      'ON002' => const ProfileFailure(ProfileFailureKind.invalidSports, 'Pick 1 to 3 different sports.'),
      'ON003' => const ProfileFailure(ProfileFailureKind.noGoals, 'Please choose at least one goal.'),
      // The only unique column a user can collide on here is the username.
      '23505' => const ProfileFailure(ProfileFailureKind.usernameTaken, 'That username is taken.'),
      '23514' => const ProfileFailure(ProfileFailureKind.invalidProfile, 'Check your name, username and bio.'),
      _ => const ProfileFailure(ProfileFailureKind.unknown, 'Something went wrong. Try again.'),
    };

/// The only place that reads or writes profiles and the sports catalog.
class ProfileRepository {
  const ProfileRepository(this._client);

  final SupabaseClient _client;

  /// Null when the user has not finished onboarding.
  Future<Profile?> fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select('id, username, display_name, bio, goals')
        .eq('id', userId)
        .maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  /// My sports with my level in each, in the order they were added.
  Future<List<SportPick>> fetchMySports(String userId) async {
    final rows = await _client
        .from('profile_sports')
        .select('sport_slug, skill_level')
        .eq('profile_id', userId)
        .order('created_at', ascending: true);
    return [
      for (final row in rows)
        SportPick(
          row['sport_slug'] as String,
          // A level this app version does not know yet shows as the lowest instead of crashing.
          SkillLevel.values.asNameMap()[row['skill_level'] as String] ?? SkillLevel.beginner,
        ),
    ];
  }

  /// Changes my name and bio. A blank bio is stored as null.
  Future<void> updateProfile(String userId, {required String displayName, required String? bio}) async {
    try {
      await _client.from('profiles').update({'display_name': displayName, 'bio': bio}).eq('id', userId);
    } on PostgrestException catch (e) {
      throw profileFailureFrom(e);
    }
  }

  Future<List<Sport>> fetchSports() async {
    // ascending: true is required; the Dart client sorts descending by default.
    final rows = await _client
        .from('sports')
        .select('slug, name')
        .eq('is_active', true)
        .order('sort_order', ascending: true);
    return rows.map(Sport.fromJson).toList();
  }

  /// A friendly early check; the database still enforces uniqueness.
  Future<bool> isUsernameTaken(String username) async {
    final row = await _client.from('profiles').select('id').eq('username', username).maybeSingle();
    return row != null;
  }

  /// Creates the profile, its sports and its goals in one step (all or nothing).
  Future<void> completeOnboarding({
    required String username,
    required String displayName,
    required String? bio,
    required List<SportPick> picks,
    required Set<PlayGoal> goals,
  }) async {
    try {
      await _client.rpc('complete_onboarding', params: {
        'p_username': username,
        'p_display_name': displayName,
        'p_bio': bio,
        'p_sports': picks.map((p) => p.toJson()).toList(),
        'p_goals': goals.map((g) => g.wire).toList(),
      });
    } on PostgrestException catch (e) {
      throw profileFailureFrom(e);
    }
  }
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(supabaseClientProvider)),
);
