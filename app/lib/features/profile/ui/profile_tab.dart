import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/popups.dart';
import '../../../core/snack.dart';
import '../../../core/sport_icon.dart';
import '../../../core/theme.dart';
import '../../auth/state/auth_providers.dart';
import '../data/models.dart';
import '../state/profile_providers.dart';
import 'change_password_dialog.dart';
import 'delete_account_dialog.dart';
import 'edit_profile_page.dart';

/// Who I am: name, bio, the sports I play with my level, my goals. Sign out and Delete account are behind the gear.
class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  void _settings(BuildContext context, WidgetRef ref, Profile profile) {
    showDarkSheet<void>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                key: const Key('profile-signout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _cream,
                  side: BorderSide(color: _cream.withValues(alpha: 0.3)),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () {
                  Navigator.of(sheet).pop();
                  ref.read(authControllerProvider.notifier).signOut();
                },
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Sign out'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('profile-password'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _cream,
                  side: BorderSide(color: _cream.withValues(alpha: 0.3)),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () async {
                  Navigator.of(sheet).pop();
                  final changed = await showDarkDialog<bool>(context: context, builder: (_) => const ChangePasswordDialog());
                  if (changed == true && context.mounted) showNotice(context, 'Password changed.');
                },
                icon: const Icon(Icons.lock_outline, size: 18),
                label: const Text('Change password'),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('profile-delete'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFF87171),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () {
                  Navigator.of(sheet).pop();
                  showDarkDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => DeleteAccountDialog(username: profile.username),
                  );
                },
                child: const Text('Delete account'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider).value;
    final media = MediaQuery.of(context);
    if (profile == null) {
      return const ColoredBox(
        color: SportifyColors.navy,
        child: Center(child: CircularProgressIndicator(color: SportifyColors.lime)),
      );
    }

    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: ColoredBox(
        color: SportifyColors.navy,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, math.max(media.padding.top - 4, 40) + 12, 20, 120),
          children: [
            _Header(profile: profile, onSettings: () => _settings(context, ref, profile)),
            if (profile.bio != null)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Text(
                  profile.bio!,
                  key: const Key('profile-bio'),
                  style: TextStyle(
                    color: _cream.withValues(alpha: 0.78),
                    fontSize: 13,
                    height: 1.6,
                    letterSpacing: 0.15,
                  ),
                ),
              ),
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
                    if (profile.goals.contains(goal)) _GoalChip(goal.label),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

const _cream = SportifyColors.cream;
const _green = SportifyColors.green;

/// The photo is not there yet, so my initial stands in, ringed in green like the picture would be.
class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.onSettings});

  final Profile profile;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 98,
          height: 98,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _green,
            boxShadow: [
              BoxShadow(color: _green.withValues(alpha: 0.12), spreadRadius: 4),
              BoxShadow(color: _green.withValues(alpha: 0.05), spreadRadius: 9),
            ],
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: SportifyColors.blue,
              border: Border.all(color: SportifyColors.navy, width: 2.5),
            ),
            child: Text(
              profile.displayName.isEmpty ? '?' : profile.displayName.characters.first.toUpperCase(),
              style: const TextStyle(color: _cream, fontSize: 38, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        const SizedBox(width: 22),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '@${profile.username}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _green, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.3),
              ),
              const SizedBox(height: 4),
              Semantics(
                header: true,
                child: Text(
                  profile.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _cream, fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: -0.7),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: OutlinedButton(
                          key: const Key('profile-edit'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _green,
                            minimumSize: const Size(0, 39),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                            side: BorderSide(color: _green.withValues(alpha: 0.55), width: 1.5),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.1),
                          ),
                          onPressed: () =>
                              Navigator.of(context)
                                  .push<void>(MaterialPageRoute(builder: (_) => EditProfilePage(profile: profile))),
                          child: const Text('Edit Profile'),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Semantics(
                    button: true,
                    label: 'Settings',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.05),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: InkWell(
                        key: const Key('profile-settings'),
                        onTap: onSettings,
                        borderRadius: BorderRadius.circular(12),
                        child: const SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(Icons.settings, size: 18, color: Color(0xFF94A3B8)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: const TextStyle(color: _cream, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2),
      ),
    ),
  );
}

class _GoalChip extends StatelessWidget {
  const _GoalChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
    ),
    child: Text(
      label,
      style: TextStyle(color: _cream.withValues(alpha: 0.8), fontSize: 12, fontWeight: FontWeight.w600),
    ),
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
        child: Center(child: CircularProgressIndicator(color: SportifyColors.lime)),
      ),
      error: (_, _) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Could not load your sports.', style: TextStyle(color: _cream.withValues(alpha: 0.8))),
          TextButton(
            key: const Key('profile-sports-retry'),
            style: TextButton.styleFrom(foregroundColor: SportifyColors.lime),
            onPressed: () => ref.invalidate(mySportsProvider),
            child: const Text('Try again'),
          ),
        ],
      ),
      // As tall as the tallest card, whatever the font.
      data: (picks) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final pick in picks)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _SportCard(
                  key: Key('my-sport-${pick.slug}'),
                  name: names[pick.slug] ?? pick.slug,
                  slug: pick.slug,
                  level: pick.level.label,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SportCard extends StatelessWidget {
  const _SportCard({super.key, required this.name, required this.slug, required this.level});

  final String name;
  final String slug;
  final String level;

  @override
  Widget build(BuildContext context) => Container(
    width: 113,
    padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: const LinearGradient(
        begin: Alignment(-0.34, -1),
        end: Alignment(0.34, 1),
        colors: [Color(0xFF0E2F56), Color(0xFF091D38)],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      boxShadow: const [BoxShadow(color: Color(0x52000000), blurRadius: 20, offset: Offset(0, 4))],
    ),
    child: Column(
      children: [
        Text(
          name.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _cream.withValues(alpha: 0.9),
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 8),
        Icon(sportIcon(slug), size: 24, color: _cream),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: _green.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _green.withValues(alpha: 0.22)),
          ),
          child: Text(
            level.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _green, fontSize: 8, fontWeight: FontWeight.w700, letterSpacing: 0.5),
          ),
        ),
      ],
    ),
  );
}
