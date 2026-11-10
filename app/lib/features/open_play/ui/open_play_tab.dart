import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../profile/state/profile_providers.dart';
import '../data/open_play.dart';
import '../state/open_play_controller.dart';
import 'create_open_play_page.dart';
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
              _GameCard(
                game: game,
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

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.onJoin, required this.onOpen});

  final OpenPlay game;
  final VoidCallback onJoin;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final label = game.joined ? 'Joined' : (game.isFull ? 'Full' : 'Join');

    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: TextStyle(color: muted)),
          ),
        ],
      ),
    );

    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('open-${game.id}'),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(game.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  Chip(label: Text(game.sportName), visualDensity: VisualDensity.compact),
                ],
              ),
              line(Icons.schedule, formatStart(game.startsAt.toLocal())),
              line(Icons.place_outlined, game.venueName),
              line(Icons.person_outline, 'Hosted by ${game.hostName}'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${game.players} of ${game.maxPlayers} players',
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  FilledButton(
                    key: Key('join-${game.id}'),
                    onPressed: game.joined || game.isFull ? null : onJoin,
                    child: Text(label),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
