import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    final wantsToMessage = await showDialog<bool>(context: context, builder: (_) => _MatchDialog(person: person));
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
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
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
    final theme = Theme.of(context);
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
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
          ),
        );
    });

    final hasCards = s.deck.isNotEmpty;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
            child: Row(
              children: [
                // Expanded and ellipsis: with large text the title gives way to the filter button.
                Expanded(
                  child: Text(
                    'Sportify',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('filter'),
                  tooltip: 'Filter',
                  onPressed: _openFilter,
                  icon: Badge(isLabelVisible: s.sport != null, child: const Icon(Icons.tune)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: hasCards
                  ? _Deck(deck: s.deck, topCard: _topCard, onSwiped: controller.swipeTop)
                  : s.loading
                      ? const Center(child: CircularProgressIndicator())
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
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _RoundButton(
                  key: const Key('nope'),
                  tooltip: 'Nope',
                  icon: Icons.close,
                  color: const Color(0xFFD64545),
                  size: 64,
                  onPressed: hasCards ? () => _topCard.fling(SwipeChoice.pass) : null,
                ),
                const SizedBox(width: 20),
                _RoundButton(
                  key: const Key('details'),
                  tooltip: 'View profile',
                  icon: Icons.info_outline,
                  color: theme.colorScheme.secondary,
                  size: 52,
                  onPressed: hasCards ? () => showCandidateDetails(context, s.deck.first) : null,
                ),
                const SizedBox(width: 20),
                _RoundButton(
                  key: const Key('like'),
                  tooltip: 'Like',
                  icon: Icons.favorite,
                  color: const Color(0xFF2E9E4F),
                  size: 64,
                  onPressed: hasCards ? () => _topCard.fling(SwipeChoice.like) : null,
                ),
              ],
            ),
          ),
        ],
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
        // little narrower and reaches a little further down, so its edge shows under
        // the one in front. The space for three levels is always reserved, so the top
        // card does not change size when the deck gets short.
        for (var i = shown.length - 1; i >= 0; i--)
          Positioned.fill(
            key: ValueKey(shown[i].id),
            child: AnimatedPadding(
              // When a card moves up a level it grows into place instead of jumping.
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: 14.0 * (2 - i), left: 10.0 * i, right: 10.0 * i),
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

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.size,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: onPressed == null ? Colors.black26 : color, size: size * 0.45),
      style: IconButton.styleFrom(
        fixedSize: Size.square(size),
        backgroundColor: Colors.white,
        elevation: 3,
        shadowColor: Colors.black26,
        shape: const CircleBorder(),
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
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(hint!, textAlign: TextAlign.center),
            ],
            const SizedBox(height: 20),
            FilledButton(key: buttonKey, onPressed: onPressed, child: Text(buttonLabel)),
          ],
        ),
      ),
    );
  }
}

class _MatchDialog extends StatelessWidget {
  const _MatchDialog({required this.person});

  final Candidate person;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text("It's a match!", style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('You and ${person.displayName} liked each other.', textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('message-match'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('Message ${person.displayName}'),
            ),
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep Swiping')),
          ],
        ),
      ),
    );
  }
}
