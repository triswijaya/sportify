import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/state/auth_providers.dart';
import '../data/open_play.dart';
import '../state/open_play_controller.dart';
import 'create_open_play_page.dart';
import 'game_chat_page.dart';

/// One game: when, where, who is in it, and the button to join or leave.
class OpenPlayDetailPage extends ConsumerWidget {
  const OpenPlayDetailPage({super.key, required this.gameId});

  final String gameId;

  Future<void> _confirmLeave(BuildContext context, WidgetRef ref) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this game?'),
        content: const Text('Your slot goes back to the others.'),
        actions: [
          TextButton(
            key: const Key('leave-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay'),
          ),
          TextButton(
            key: const Key('leave-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (leave == true) ref.read(openPlayControllerProvider.notifier).leave(gameId);
  }

  Future<void> _edit(BuildContext context, OpenPlay game) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => CreateOpenPlayPage(editing: game)));
    if (saved == true) _say(messenger, 'Game updated.');
  }

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final cancel = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this game?'),
        content: const Text('The game is removed and everyone who joined loses their slot.'),
        actions: [
          TextButton(
            key: const Key('cancel-keep'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep game'),
          ),
          TextButton(
            key: const Key('cancel-confirm'),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel game'),
          ),
        ],
      ),
    );
    if (cancel != true) return;

    final error = await ref.read(openPlayControllerProvider.notifier).cancel(gameId);
    if (error == null) {
      navigator.pop();
      _say(messenger, 'Game cancelled.');
    } else {
      _say(messenger, error);
    }
  }

  void _say(ScaffoldMessengerState messenger, String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(openPlayControllerProvider.select((s) => s.games.where((g) => g.id == gameId).firstOrNull));

    // Someone joined or left (me included): the list of people is out of date.
    ref.listen(
      openPlayControllerProvider.select((s) {
        final g = s.games.where((g) => g.id == gameId).firstOrNull;
        return (g?.players, g?.joined);
      }),
      (_, _) => ref.invalidate(participantsProvider(gameId)),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Game')),
      body: game == null
          ? const Center(child: Text('This game is no longer available.'))
          : _Body(
              game: game,
              onLeave: () => _confirmLeave(context, ref),
              onEdit: () => _edit(context, game),
              onCancel: () => _confirmCancel(context, ref),
            ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.game, required this.onLeave, required this.onEdit, required this.onCancel});

  final OpenPlay game;
  final VoidCallback onLeave;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.65);
    final people = ref.watch(participantsProvider(game.id));
    final isHost = game.hostId == ref.watch(currentUserIdProvider);
    final controller = ref.read(openPlayControllerProvider.notifier);

    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: muted),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );

    final Widget action;
    if (isHost) {
      action = Row(
        children: [
          Expanded(
            child: OutlinedButton(
              key: const Key('detail-cancel'),
              style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
              onPressed: onCancel,
              child: const Text('Cancel game'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton(key: const Key('detail-edit'), onPressed: onEdit, child: const Text('Edit game')),
          ),
        ],
      );
    } else if (game.joined) {
      action = OutlinedButton(key: const Key('detail-action'), onPressed: onLeave, child: const Text('Leave game'));
    } else if (game.isFull) {
      action = const FilledButton(key: Key('detail-action'), onPressed: null, child: Text('Full'));
    } else {
      action = FilledButton(
        key: const Key('detail-action'),
        onPressed: () => controller.join(game.id),
        child: const Text('Join game'),
      );
    }

    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        game.title,
                        style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Chip(label: Text(game.sportName), visualDensity: VisualDensity.compact),
                  ],
                ),
                line(Icons.schedule, formatStart(game.startsAt.toLocal())),
                line(Icons.place_outlined, game.venueName),
                line(Icons.person_outline, 'Hosted by ${game.hostName}'),
                const SizedBox(height: 24),
                Text(
                  '${game.players} of ${game.maxPlayers} players',
                  key: const Key('detail-count'),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                // Only the people in the game can read or write in its chat.
                if (game.joined)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      key: const Key('detail-chat'),
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => GameChatPage(gameId: game.id, title: game.title),
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: const Text('Game chat'),
                    ),
                  ),
                people.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        const Text('Could not load the players.'),
                        const SizedBox(height: 8),
                        TextButton(
                          key: const Key('participants-retry'),
                          onPressed: () => ref.invalidate(participantsProvider(game.id)),
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                  data: (list) => Column(
                    children: [
                      for (final p in list)
                        ListTile(
                          key: Key('player-${p.id}'),
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(child: Text(p.displayName.characters.first.toUpperCase())),
                          title: Text(p.displayName),
                          subtitle: Text('@${p.username}'),
                          trailing: p.id == game.hostId ? const Chip(label: Text('Host')) : null,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: SizedBox(width: double.infinity, child: action),
          ),
        ],
      ),
    );
  }
}
