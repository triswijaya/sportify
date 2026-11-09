import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/data/models.dart';
import '../../profile/state/profile_providers.dart';
import '../state/onboarding_controller.dart';

/// The four setup steps: sports, levels, goals, profile.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  // Held here, not in the controller, so typed text survives going back and forth.
  final _displayName = TextEditingController();
  final _username = TextEditingController();
  final _bio = TextEditingController();

  static const _stepCount = 4;

  @override
  void dispose() {
    _displayName.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = ref.watch(onboardingControllerProvider);
    final controller = ref.read(onboardingControllerProvider.notifier);

    final (heading, sub) = switch (s.step) {
      0 => ('What do you want to play?', 'Pick up to 3'),
      1 => ('How would you describe yourself?', null),
      2 => ("What's your goal right now?", 'Pick all that apply'),
      _ => ('Complete your profile', 'Tell us about yourself'),
    };
    final isLast = s.step == _stepCount - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SizedBox.square(
                    dimension: 48,
                    child: s.step > 0
                        ? IconButton(
                            key: const Key('back'),
                            icon: const Icon(Icons.arrow_back),
                            tooltip: 'Back',
                            onPressed: s.busy ? null : controller.back,
                          )
                        : null,
                  ),
                  Expanded(child: _Progress(step: s.step, count: _stepCount)),
                  const SizedBox.square(dimension: 48),
                ],
              ),
              const SizedBox(height: 16),
              Text(heading, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              if (sub != null) ...[
                const SizedBox(height: 4),
                Text(sub, style: theme.textTheme.bodyMedium),
              ],
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: switch (s.step) {
                    0 => _SportsStep(state: s),
                    1 => _LevelsStep(state: s),
                    2 => _GoalsStep(state: s),
                    _ => _ProfileStep(displayName: _displayName, username: _username, bio: _bio),
                  },
                ),
              ),
              if (s.message != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(s.message!, style: TextStyle(color: theme.colorScheme.error)),
                ),
              FilledButton(
                key: const Key('continue'),
                onPressed: s.busy
                    ? null
                    : () => isLast
                        ? controller.finish(displayName: _displayName.text, username: _username.text, bio: _bio.text)
                        : controller.next(),
                child: s.busy
                    ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(isLast ? 'Finish Setup' : 'Next'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.step, required this.count});

  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: Container(
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i <= step ? scheme.primary : scheme.onSurface.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    );
  }
}

/// A tappable card that shows a check mark when chosen.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({super.key, required this.selected, required this.onTap, required this.child});

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primary.withValues(alpha: 0.08) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? scheme.primary : scheme.onSurface.withValues(alpha: 0.15), width: 2),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Stack(
            children: [
              Padding(padding: const EdgeInsets.all(12), child: Center(child: child)),
              if (selected)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(Icons.check_circle, size: 18, color: scheme.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// The app maps a sport's stable slug to an icon; the name comes from the database.
IconData _sportIcon(String slug) => switch (slug) {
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

class _SportsStep extends ConsumerWidget {
  const _SportsStep({required this.state});

  final OnboardingState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sports = ref.watch(sportsProvider);
    return sports.when(
      loading: () => const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
      error: (_, _) => Column(
        children: [
          const Text('Could not load sports.'),
          TextButton(onPressed: () => ref.invalidate(sportsProvider), child: const Text('Try again')),
        ],
      ),
      data: (list) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        children: [
          for (final sport in list)
            _ChoiceCard(
              key: Key('sport-${sport.slug}'),
              selected: state.picks.any((p) => p.slug == sport.slug),
              onTap: () => ref.read(onboardingControllerProvider.notifier).toggleSport(sport.slug),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_sportIcon(sport.slug), size: 32),
                  const SizedBox(height: 8),
                  Text(sport.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The three level cards of the setup flow, and the database level each one means.
const _levelCards = [
  (level: SkillLevel.beginner, name: 'Beginner', description: 'Just starting out', emoji: '🌱'),
  (level: SkillLevel.intermediate, name: 'Casual', description: 'Play for fun', emoji: '😊'),
  (level: SkillLevel.advanced, name: 'Competitive', description: 'Play to improve', emoji: '🔥'),
];

class _LevelsStep extends ConsumerWidget {
  const _LevelsStep({required this.state});

  final OnboardingState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = {for (final s in ref.watch(sportsProvider).value ?? const <Sport>[]) s.slug: s.name};
    final controller = ref.read(onboardingControllerProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final pick in state.picks) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              names[pick.slug] ?? pick.slug,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          // Height follows the content (large fonts, narrow screens), and the
          // three cards of a row are stretched to the same height.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final card in _levelCards)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _ChoiceCard(
                        key: Key('level-${pick.slug}-${card.level.name}'),
                        selected: pick.level == card.level,
                        onTap: () => controller.setLevel(pick.slug, card.level),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(card.emoji, style: const TextStyle(fontSize: 28)),
                            const SizedBox(height: 4),
                            Text(card.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
                            Text(card.description, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ],
    );
  }
}

class _GoalsStep extends ConsumerWidget {
  const _GoalsStep({required this.state});

  final OnboardingState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(onboardingControllerProvider.notifier);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final goal in PlayGoal.values)
          FilterChip(
            key: Key('goal-${goal.wire}'),
            label: Text(goal.label),
            selected: state.goals.contains(goal),
            onSelected: (_) => controller.toggleGoal(goal),
          ),
      ],
    );
  }
}

// shortcut: no profile photo yet (needs a Storage bucket), and the username is checked on Finish, not while typing
class _ProfileStep extends StatelessWidget {
  const _ProfileStep({required this.displayName, required this.username, required this.bio});

  final TextEditingController displayName;
  final TextEditingController username;
  final TextEditingController bio;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          key: const Key('displayName'),
          controller: displayName,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          maxLength: 30,
          decoration: const InputDecoration(labelText: 'Display Name'),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('username'),
          controller: username,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          maxLength: 30,
          decoration: const InputDecoration(labelText: 'Username'),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('bio'),
          controller: bio,
          maxLines: 3,
          maxLength: 150,
          decoration: const InputDecoration(labelText: 'Bio (optional)', alignLabelWithHint: true),
        ),
      ],
    );
  }
}
