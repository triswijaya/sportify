import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../../profile/state/profile_providers.dart';
import '../data/open_play.dart';
import '../state/open_play_controller.dart';
import 'create_open_play_page.dart';
import 'game_card.dart';
import 'open_play_detail_page.dart';

/// Games anyone can join, soonest first.
class OpenPlayTab extends ConsumerWidget {
  const OpenPlayTab({super.key});

  Future<void> _openFilter(BuildContext context, WidgetRef ref) {
    final controller = ref.read(openPlayControllerProvider.notifier);
    final current = ref.read(openPlayControllerProvider).sport;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Consumer(
          builder: (context, ref, _) {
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
          },
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final created = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const CreateOpenPlayPage()));
    if (created == true) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Game created.'), behavior: SnackBarBehavior.floating));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final s = ref.watch(openPlayControllerProvider);
    final controller = ref.read(openPlayControllerProvider.notifier);
    final visible = s.visible(DateTime.now());
    final me = ref.watch(currentUserIdProvider);

    ref.listen(openPlayControllerProvider.select((s) => s.message), (_, text) {
      if (text == null) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
    });

    final Widget body;
    if (s.games.isEmpty && s.loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (s.games.isEmpty && s.error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s.error!),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('open-play-retry'),
              onPressed: controller.reload,
              child: const Text('Try again'),
            ),
          ],
        ),
      );
    } else {
      // Always a list, so pulling down refreshes even when it is empty.
      body = RefreshIndicator(
        onRefresh: controller.reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 120),
                child: Center(
                  child: Text(
                    s.games.isEmpty ? 'No games coming up.' : 'No games match.',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
            for (final game in visible)
              GameCard(
                game: game,
                isMine: game.hostId == me,
                onJoin: () => controller.join(game.id),
                onOpen: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => OpenPlayDetailPage(gameId: game.id))),
              ),
          ],
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Open Play',
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                // On a narrow screen or with large text the label would squeeze the title: keep just the icon.
                if (MediaQuery.sizeOf(context).width < 400 || MediaQuery.textScalerOf(context).scale(16) > 20)
                  IconButton.filledTonal(
                    key: const Key('open-play-create'),
                    tooltip: 'Create a game',
                    onPressed: () => _create(context),
                    icon: const Icon(Icons.add),
                  )
                else
                  FilledButton.tonalIcon(
                    key: const Key('open-play-create'),
                    onPressed: () => _create(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Create'),
                  ),
                IconButton(
                  key: const Key('open-play-filter'),
                  tooltip: 'Filter',
                  onPressed: () => _openFilter(context, ref),
                  icon: Badge(isLabelVisible: s.sport != null, child: const Icon(Icons.tune)),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              key: const Key('open-play-search'),
              onChanged: controller.setQuery,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search games, venue, or sport...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                for (final f in GameFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      key: Key('chip-${f.name}'),
                      label: Text(f.label),
                      selected: s.filter == f,
                      onSelected: (_) => controller.setFilter(f),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
