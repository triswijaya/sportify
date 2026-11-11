import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sport_icon.dart';
import '../../../core/theme.dart';
import '../../auth/state/auth_providers.dart';
import '../data/models.dart';
import '../state/profile_providers.dart';
import 'delete_account_dialog.dart';
import 'edit_profile_page.dart';

/// Who I am: name, bio, the sports I play with my level, my goals, and Sign out.
class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider).value;
    if (profile == null) return const Center(child: CircularProgressIndicator());

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _Hero(profile: profile),
          const _Heading('My sports'),
          const _Sports(),
          if (profile.goals.isNotEmpty) ...[
            const _Heading('My goals'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // The enum order, so the list does not move around between loads.
                for (final goal in PlayGoal.values)
                  if (profile.goals.contains(goal)) Chip(label: Text(goal.label)),
              ],
            ),
          ],
          const SizedBox(height: 28),
          OutlinedButton.icon(
            key: const Key('profile-signout'),
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
          ),
          TextButton(
            key: const Key('profile-delete'),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (_) => DeleteAccountDialog(username: profile.username),
            ),
            child: const Text('Delete account'),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    const cream = SportifyColors.cream;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [SportifyColors.navy, SportifyColors.blue],
        ),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: SportifyColors.lime,
            child: Text(
              profile.displayName.characters.first.toUpperCase(),
              style: const TextStyle(color: SportifyColors.navy, fontSize: 34, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            profile.displayName,
            textAlign: TextAlign.center,
            style: const TextStyle(color: cream, fontSize: 24, fontWeight: FontWeight.w800),
          ),
          Text('@${profile.username}', style: TextStyle(color: cream.withValues(alpha: 0.65))),
          if (profile.bio != null) ...[
            const SizedBox(height: 10),
            Text(
              profile.bio!,
              key: const Key('profile-bio'),
              textAlign: TextAlign.center,
              style: TextStyle(color: cream.withValues(alpha: 0.85), fontSize: 14),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            key: const Key('profile-edit'),
            style: OutlinedButton.styleFrom(
              foregroundColor: cream,
              side: BorderSide(color: cream.withValues(alpha: 0.5)),
            ),
            onPressed: () =>
                Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => EditProfilePage(profile: profile))),
            child: const Text('Edit profile'),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
  );
}

class _Sports extends ConsumerWidget {
  const _Sports();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(mySportsProvider);
    final names = {for (final s in ref.watch(sportsProvider).value ?? const <Sport>[]) s.slug: s.name};

    return mine.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Column(
        children: [
          const Text('Could not load your sports.'),
          TextButton(
            key: const Key('profile-sports-retry'),
            onPressed: () => ref.invalidate(mySportsProvider),
            child: const Text('Try again'),
          ),
        ],
      ),
      data: (picks) => Column(
        children: [
          for (final pick in picks)
            ListTile(
              key: Key('my-sport-${pick.slug}'),
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: SportifyColors.blue,
                foregroundColor: SportifyColors.cream,
                child: Icon(sportIcon(pick.slug)),
              ),
              title: Text(names[pick.slug] ?? pick.slug),
              trailing: Chip(label: Text(pick.level.label), visualDensity: VisualDensity.compact),
            ),
        ],
      ),
    );
  }
}
