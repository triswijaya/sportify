import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/popups.dart';
import '../../../core/theme.dart';
import '../../chat/ui/conversation_page.dart';
import '../../profile/state/profile_providers.dart';
import '../data/candidate.dart';
import '../state/swipe_controller.dart';
import 'candidate_card.dart';
import 'swipeable_card.dart';

/// The swipe deck: a stack of cards with Nope, View profile and Like underneath.
class SwipePage extends ConsumerStatefulWidget {
  const SwipePage({super.key});

  @override
  ConsumerState<SwipePage> createState() => _SwipePageState();
}

class _SwipePageState extends ConsumerState<SwipePage> {
  // Lets the buttons send the top card away with the same animation as a drag.
  final _topCard = SwipeableCardController();

  Future<void> _showMatch(Candidate person) async {
    final wantsToMessage = await showDarkDialog<bool>(context: context, builder: (_) => _MatchDialog(person: person));
    if (!mounted) return;
    ref.read(swipeControllerProvider.notifier).dismissMatch();
    if (wantsToMessage == true) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => ConversationPage(otherId: person.id, name: person.displayName)),
      );
    }
  }

  Future<void> _openFilter() {
    final controller = ref.read(swipeControllerProvider.notifier);
    final current = ref.read(swipeControllerProvider).sport;
    return showDarkSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Consumer(builder: (context, ref, _) {
          final sports = ref.watch(sportsProvider).value ?? const [];
          void pick(String? slug) {
            Navigator.of(context).pop();
            controller.setSport(slug);
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(label: const Text('All sports'), selected: current == null, onSelected: (_) => pick(null)),
                for (final sport in sports)
                  ChoiceChip(
                    label: Text(sport.name),
                    selected: current == sport.slug,
                    onSelected: (_) => pick(sport.slug),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(swipeControllerProvider);
    final controller = ref.read(swipeControllerProvider.notifier);

    ref.listen(swipeControllerProvider.select((s) => s.match), (_, person) {
      if (person != null) _showMatch(person);
    });
    ref.listen(swipeControllerProvider.select((s) => s.message), (_, text) {
      if (text == null) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(text),
            // Floats above the Nope / Like buttons: a bar along the bottom edge would cover
            // them, and "Try again" needs them.
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 190),
          ),
        );
    });

    final hasCards = s.deck.isNotEmpty;
    final media = MediaQuery.of(context);
    // Under the buttons: the floating bar and the gap above it.
    final below = (media.padding.bottom > 32 ? media.padding.bottom : 32.0) + 78;

    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: ColoredBox(
        color: SportifyColors.navy,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(3, 0, 16, 4),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/images/logo/logoswipe.png',
                      height: 76,
                      cacheHeight: 228,
                      fit: BoxFit.contain,
                      semanticLabel: 'Sportify',
                      errorBuilder: (_, _, _) => const SizedBox(height: 76),
                    ),
                    const Spacer(),
                    IconButton(
                      key: const Key('filter'),
                      tooltip: 'Filter',
                      onPressed: _openFilter,
                      icon: Badge(
                        isLabelVisible: s.sport != null,
                        backgroundColor: SportifyColors.lime,
                        child: const Icon(Icons.tune, size: 20, color: Color(0xFF94A3B8)),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                  child: hasCards
                      ? _Deck(deck: s.deck, topCard: _topCard, onSwiped: controller.swipeTop)
                      : s.loading
                      ? const Center(child: CircularProgressIndicator(color: SportifyColors.lime))
                      : s.error != null
                      ? _Notice(
                          icon: Icons.wifi_off,
                          text: s.error!,
                          buttonKey: const Key('retry'),
                          buttonLabel: 'Try again',
                          onPressed: controller.reload,
                        )
                      : _Notice(
                          icon: Icons.sports_handball,
                          text: "You've seen everyone for now.",
                          hint: 'Check back later, or try a different sport.',
                          buttonKey: const Key('refresh'),
                          buttonLabel: 'Refresh',
                          onPressed: controller.reload,
                        ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, below),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _RoundButton(
                      key: const Key('nope'),
                      tooltip: 'Nope',
                      icon: Icons.close,
                      color: const Color(0xFFEF4444),
                      onPressed: hasCards ? () => _topCard.fling(SwipeChoice.pass) : null,
                    ),
                    const SizedBox(width: 14),
                    _RoundButton(
                      key: const Key('details'),
                      tooltip: 'View profile',
                      icon: Icons.info,
                      color: const Color(0xFF38BDF8),
                      onPressed: hasCards ? () => showCandidateDetails(context, s.deck.first) : null,
                    ),
                    const SizedBox(width: 14),
                    _RoundButton(
                      key: const Key('like'),
                      tooltip: 'Like',
                      icon: Icons.favorite,
                      color: SportifyColors.green,
                      onPressed: hasCards ? () => _topCard.fling(SwipeChoice.like) : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Up to three cards: the top one is draggable, the ones behind peek out below it.
class _Deck extends StatelessWidget {
  const _Deck({required this.deck, required this.topCard, required this.onSwiped});

  final List<Candidate> deck;
  final SwipeableCardController topCard;
  final ValueChanged<SwipeChoice> onSwiped;

  @override
  Widget build(BuildContext context) {
    final shown = deck.take(3).toList();
    return Stack(
      children: [
        // Painted back to front, so the top card ends up last. Each card behind is a
        // little narrower and starts a little lower, so it shows while the card in front
        // is being dragged away. All of them end at the same line, so the top card does
        // not change size when the deck gets short.
        for (var i = shown.length - 1; i >= 0; i--)
          Positioned.fill(
            key: ValueKey(shown[i].id),
            child: AnimatedPadding(
              // When a card moves up a level it grows into place instead of jumping.
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(top: 25.0 * i, left: 9.0 * i, right: 9.0 * i),
              child: SwipeableCard(
                enabled: i == 0,
                controller: topCard,
                onSwiped: onSwiped,
                child: CandidateCard(key: Key('card-${shown[i].id}'), candidate: shown[i]),
              ),
            ),
          ),
      ],
    );
  }
}

/// A round 62 point button on the blue of the bar, ringed and glowing in its own colour.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: enabled ? [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 4))] : null,
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: enabled ? color : color.withValues(alpha: 0.3), size: 26),
        style: IconButton.styleFrom(
          fixedSize: const Size.square(62),
          backgroundColor: SportifyColors.blue,
          disabledBackgroundColor: SportifyColors.blue.withValues(alpha: 0.5),
          shape: CircleBorder(side: BorderSide(color: color.withValues(alpha: enabled ? 0.35 : 0.15), width: 2)),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.text,
    this.hint,
    required this.buttonKey,
    required this.buttonLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String text;
  final String? hint;
  final Key buttonKey;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: SportifyColors.lime),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(color: SportifyColors.cream),
            ),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(hint!, textAlign: TextAlign.center, style: TextStyle(color: SportifyColors.cream.withValues(alpha: 0.7))),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: buttonKey,
              onPressed: onPressed,
              style: FilledButton.styleFrom(backgroundColor: SportifyColors.lime, foregroundColor: SportifyColors.navy),
              child: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two round letters leaning together with a heart between them, and the way on.
class _MatchDialog extends ConsumerWidget {
  const _MatchDialog({required this.person});

  final Candidate person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myProfileProvider).value?.displayName ?? '';

    Widget avatar(String name, double angle) => Transform.rotate(
      angle: angle,
      child: Container(
        width: 86,
        height: 86,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: SportifyColors.blue,
          border: Border.all(color: const Color(0xFF0D2A4A), width: 3),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 8))],
        ),
        child: Text(
          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: const TextStyle(color: SportifyColors.cream, fontSize: 34, fontWeight: FontWeight.w800),
        ),
      ),
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  avatar(me, -0.07),
                  Transform.translate(
                    offset: const Offset(-8, 0),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: SportifyColors.navy,
                        border: Border.all(color: const Color(0xFF0D2A4A), width: 2),
                        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 12, offset: Offset(0, 4))],
                      ),
                      child: const Icon(Icons.favorite, size: 18, color: SportifyColors.green),
                    ),
                  ),
                  Transform.translate(offset: const Offset(-16, 0), child: avatar(person.displayName, 0.07)),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                "It's a match!",
                style: TextStyle(color: SportifyColors.green, fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Text(
                'You and ${person.displayName} liked each other.',
                textAlign: TextAlign.center,
                style: TextStyle(color: SportifyColors.cream.withValues(alpha: 0.8), fontSize: 14, height: 1.45),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('message-match'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('Message ${person.displayName}'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(foregroundColor: SportifyColors.cream.withValues(alpha: 0.6)),
                child: const Text('Keep Swiping'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
