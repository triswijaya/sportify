import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/brand_background.dart';
import '../../../core/theme.dart';
import '../../profile/data/models.dart';
import '../../profile/state/profile_providers.dart';
import '../state/onboarding_controller.dart';
import '../state/username_check.dart';

const _cream = SportifyColors.cream;
const _lime = SportifyColors.lime;

/// The four setup steps: sports, levels, goals, profile. On the brand gradient, like the sign-in screens.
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
    final s = ref.watch(onboardingControllerProvider);
    final controller = ref.read(onboardingControllerProvider.notifier);
    final media = MediaQuery.of(context);

    final (heading, sub) = switch (s.step) {
      0 => ('What do you want to play?', 'Pick up to 3'),
      1 => ('How would you describe yourself?', null),
      2 => ("What's your goal right now?", 'Pick all that apply'),
      _ => ('Complete your profile', 'Tell us about yourself'),
    };
    final isLast = s.step == _stepCount - 1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery(
        // Fixed-size controls: keep their shape when text is enlarged.
        data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
        child: Scaffold(
          backgroundColor: SportifyColors.navy,
          body: BrandBackground(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(24, math.max(media.padding.top - 4, 40) + 4, 24, 28),
                      child: _Progress(step: s.step, count: _stepCount),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                heading,
                                style: const TextStyle(
                                  color: _cream,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.4,
                                  height: 1.12,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (sub != null)
                              Text(sub, style: TextStyle(color: _cream.withValues(alpha: 0.65), fontSize: 14)),
                            SizedBox(height: sub == null ? 16 : 22),
                            switch (s.step) {
                              0 => _SportsStep(state: s),
                              1 => _LevelsStep(state: s),
                              2 => _GoalsStep(state: s),
                              _ => _ProfileStep(displayName: _displayName, username: _username, bio: _bio),
                            },
                            // Not twice: a taken username is already said under its field.
                            if (s.message != null && s.message != ref.watch(usernameCheckProvider).message)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Text(
                                  s.message!,
                                  style: const TextStyle(
                                    color: Color(0xEBF87171),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            _NextButton(
                              busy: s.busy,
                              label: isLast ? 'Finish Setup' : 'Next',
                              onTap: () => isLast
                                  ? controller.finish(
                                      displayName: _displayName.text,
                                      username: _username.text,
                                      bio: _bio.text,
                                    )
                                  : controller.next(),
                            ),
                            if (s.step > 0)
                              Center(
                                child: TextButton(
                                  key: const Key('back'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: _cream.withValues(alpha: 0.8),
                                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                  onPressed: s.busy ? null : controller.back,
                                  child: const Text('Back'),
                                ),
                              ),
                            SizedBox(height: 32 + media.padding.bottom),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Four bars, as many lit as steps reached.
class _Progress extends StatelessWidget {
  const _Progress({required this.step, required this.count});

  final int step;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Step ${step + 1} of $count',
    child: Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 5,
              decoration: BoxDecoration(
                color: i <= step ? _lime : Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _NextButton extends StatelessWidget {
  const _NextButton({required this.busy, required this.label, required this.onTap});

  final bool busy;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: _lime,
        borderRadius: BorderRadius.circular(999),
        boxShadow: const [BoxShadow(color: Color(0x47000000), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: FilledButton(
        key: const Key('continue'),
        onPressed: busy ? null : onTap,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: SportifyColors.navy,
          disabledForegroundColor: SportifyColors.navy,
          shadowColor: Colors.transparent,
          minimumSize: const Size.fromHeight(56),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.15),
        ),
        child: busy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: SportifyColors.navy),
              )
            : Text(label),
      ),
    ),
  );
}

/// A glassy card; lime when chosen. Content is up to the caller.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({super.key, required this.selected, required this.onTap, required this.child, this.padding});

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? _lime.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.08),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? _lime.withValues(alpha: 0.45) : Colors.white.withValues(alpha: 0.14)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(padding: padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 14), child: child),
      ),
    ),
  );
}

class _SportsStep extends ConsumerWidget {
  const _SportsStep({required this.state});

  final OnboardingState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sports = ref.watch(sportsProvider);
    return sports.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator(color: _lime)),
      ),
      error: (_, _) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('Could not load sports.', style: TextStyle(color: _cream)),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: _lime),
            onPressed: () => ref.invalidate(sportsProvider),
            child: const Text('Try again'),
          ),
        ],
      ),
      data: (list) => Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: LayoutBuilder(
          builder: (context, box) {
            final width = (box.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final sport in list)
                  SizedBox(
                    width: width,
                    child: _SportCard(
                      key: Key('sport-${sport.slug}'),
                      name: sport.name,
                      selected: state.picks.any((p) => p.slug == sport.slug),
                      onTap: () => ref.read(onboardingControllerProvider.notifier).toggleSport(sport.slug),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SportCard extends StatelessWidget {
  const _SportCard({super.key, required this.name, required this.selected, required this.onTap});

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _ChoiceCard(
    selected: selected,
    onTap: onTap,
    child: Row(
      children: [
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? _lime : _cream.withValues(alpha: 0.85),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? _lime : Colors.transparent,
            border: Border.all(color: selected ? _lime : Colors.white.withValues(alpha: 0.25), width: 1.5),
          ),
          child: selected ? const Icon(Icons.check, size: 12, color: SportifyColors.navy) : null,
        ),
      ],
    ),
  );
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
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              (names[pick.slug] ?? pick.slug).toUpperCase(),
              style: TextStyle(
                color: _cream.withValues(alpha: 0.55),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.85,
              ),
            ),
          ),
          // Height follows the content (large fonts, narrow screens), and the
          // cards of a row are stretched to the same height.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, card) in _levelCards.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _ChoiceCard(
                      key: Key('level-${pick.slug}-${card.level.name}'),
                      selected: pick.level == card.level,
                      onTap: () => controller.setLevel(pick.slug, card.level),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(card.emoji, style: const TextStyle(fontSize: 22, height: 1)),
                          const SizedBox(height: 5),
                          Text(
                            card.name,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: pick.level == card.level ? _lime : _cream.withValues(alpha: 0.82),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            card.description,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: _cream.withValues(alpha: 0.45), fontSize: 10.5, height: 1.35),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final goal in PlayGoal.values)
            _GoalChip(
              key: Key('goal-${goal.wire}'),
              label: goal.label,
              selected: state.goals.contains(goal),
              onTap: () => controller.toggleGoal(goal),
            ),
        ],
      ),
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? _lime.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.09),
      shape: StadiumBorder(
        side: BorderSide(color: selected ? _lime.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.20)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _lime : _cream.withValues(alpha: 0.82),
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
  );
}

// shortcut: no profile photo yet (needs a Storage bucket)
class _ProfileStep extends StatelessWidget {
  const _ProfileStep({required this.displayName, required this.username, required this.bio});

  final TextEditingController displayName;
  final TextEditingController username;
  final TextEditingController bio;

  @override
  Widget build(BuildContext context) {
    InputDecoration decoration(String hint) {
      OutlineInputBorder border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color),
      );
      return InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: _cream.withValues(alpha: 0.35), fontSize: 14, fontWeight: FontWeight.w400),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.10),
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: border(Colors.white.withValues(alpha: 0.22)),
        enabledBorder: border(Colors.white.withValues(alpha: 0.22)),
        focusedBorder: border(_lime.withValues(alpha: 0.6)),
      );
    }

    const text = TextStyle(color: _cream, fontSize: 14, fontWeight: FontWeight.w500);
    Widget field(String label, Widget input) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label.toUpperCase(),
              style: TextStyle(
                color: _cream.withValues(alpha: 0.62),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.85,
              ),
            ),
          ),
          input,
        ],
      ),
    );

    return Column(
      children: [
        // The photo is not there yet, so the first letter of the name stands in for it.
        Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: displayName,
            builder: (context, value, _) {
              final name = value.text.trim();
              return Container(
                width: 88,
                height: 88,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: SportifyColors.blue,
                  border: Border.all(color: SportifyColors.green, width: 3),
                  boxShadow: const [BoxShadow(color: Color(0x52000000), blurRadius: 20, offset: Offset(0, 4))],
                ),
                child: Text(
                  name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                  style: const TextStyle(color: _cream, fontSize: 36, fontWeight: FontWeight.w800),
                ),
              );
            },
          ),
        ),
        field(
          'Display Name',
          TextField(
            key: const Key('displayName'),
            controller: displayName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            maxLength: 30,
            style: text,
            cursorColor: _lime,
            decoration: decoration('Your name'),
          ),
        ),
        field(
          'Username',
          Consumer(
            builder: (context, ref, _) {
              final check = ref.watch(usernameCheckProvider);
              final color = switch (check.status) {
                UsernameStatus.available => SportifyColors.green,
                UsernameStatus.taken => const Color(0xEBF87171),
                _ => _cream.withValues(alpha: 0.55),
              };
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    key: const Key('username'),
                    controller: username,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.next,
                    maxLength: 30,
                    style: text,
                    cursorColor: _lime,
                    decoration: decoration('yourname'),
                    onChanged: ref.read(usernameCheckProvider.notifier).check,
                  ),
                  if (check.message case final message?)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      // Read out when it changes, so a screen reader user hears "taken" too.
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          message,
                          key: const Key('usernameStatus'),
                          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        field(
          'Bio (optional)',
          TextField(
            key: const Key('bio'),
            controller: bio,
            minLines: 3,
            maxLines: 5,
            maxLength: 150,
            style: text,
            cursorColor: _lime,
            decoration: decoration('Tell people a little about you'),
          ),
        ),
      ],
    );
  }
}
