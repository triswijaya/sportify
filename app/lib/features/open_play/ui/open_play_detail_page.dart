import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/popups.dart';
import '../../../core/sport_icon.dart';
import '../../../core/theme.dart';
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
    final leave = await showDarkDialog<bool>(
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
    final cancel = await showDarkDialog<bool>(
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
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      ),
    );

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

    final media = MediaQuery.of(context);
    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: Scaffold(
        backgroundColor: SportifyColors.navy,
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(18, math.max(media.padding.top - 4, 40), 18, 14),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: 'Back',
                    excludeSemantics: true,
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.07),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                      child: InkWell(
                        key: const Key('detail-back'),
                        onTap: () => Navigator.of(context).maybePop(),
                        borderRadius: BorderRadius.circular(12),
                        child: const SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(Icons.chevron_left, size: 22, color: _cream),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Game',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _cream, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: game == null
                  ? const Center(
                      child: Text('This game is no longer available.', style: TextStyle(color: _cream)),
                    )
                  : _Body(
                      game: game,
                      onLeave: () => _confirmLeave(context, ref),
                      onEdit: () => _edit(context, game),
                      onCancel: () => _confirmCancel(context, ref),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

const _card = Color(0xFF0D2A4A);
const _cream = SportifyColors.cream;
const _green = SportifyColors.green;

BoxDecoration _cardDecoration(double radius) => BoxDecoration(
  color: _card,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
  boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 20, offset: Offset(0, 4))],
);

class _Body extends ConsumerWidget {
  const _Body({required this.game, required this.onLeave, required this.onEdit, required this.onCancel});

  final OpenPlay game;
  final VoidCallback onLeave;
  final VoidCallback onEdit;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = ref.watch(participantsProvider(game.id));
    final isHost = game.hostId == ref.watch(currentUserIdProvider);
    final controller = ref.read(openPlayControllerProvider.notifier);
    final bottom = math.max(MediaQuery.paddingOf(context).bottom, 20.0);

    Widget meta(IconData icon, String text, {Key? key}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, size: 12, color: _cream.withValues(alpha: 0.45)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              key: key,
              style: TextStyle(color: _cream.withValues(alpha: 0.72), fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    // One 54 point button, or two when the game is mine.
    Widget actionButton({
      required Key key,
      required String label,
      required BoxDecoration decoration,
      required Color color,
      required VoidCallback? onPressed,
    }) => DecoratedBox(
      decoration: decoration,
      child: FilledButton(
        key: key,
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: color,
          disabledForegroundColor: color,
          shadowColor: Colors.transparent,
          minimumSize: const Size.fromHeight(54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 0.2),
        ),
        child: Text(label),
      ),
    );

    final secondary = BoxDecoration(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
    );
    final Widget action;
    if (isHost) {
      action = Row(
        children: [
          Expanded(
            child: actionButton(
              key: const Key('detail-cancel'),
              label: 'Cancel game',
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
              ),
              color: const Color(0xFFF87171),
              onPressed: onCancel,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: actionButton(
              key: const Key('detail-edit'),
              label: 'Edit game',
              decoration: BoxDecoration(
                color: SportifyColors.lime.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: SportifyColors.lime.withValues(alpha: 0.35), width: 1.5),
              ),
              color: SportifyColors.lime,
              onPressed: onEdit,
            ),
          ),
        ],
      );
    } else if (game.joined) {
      action = actionButton(
        key: const Key('detail-action'),
        label: 'Leave game',
        decoration: secondary,
        color: _cream,
        onPressed: onLeave,
      );
    } else if (game.isFull) {
      action = actionButton(
        key: const Key('detail-action'),
        label: 'Full',
        decoration: secondary,
        color: _cream.withValues(alpha: 0.40),
        onPressed: null,
      );
    } else {
      action = actionButton(
        key: const Key('detail-action'),
        label: 'Join Now',
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_green, SportifyColors.darkGreen],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: SportifyColors.darkGreen.withValues(alpha: 0.40),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        color: _cream,
        onPressed: () => controller.join(game.id),
      );
    }

    final statusColor = game.isFull ? const Color(0xFFF87171) : _green;
    final statusTint = game.isFull ? const Color(0xFFEF4444).withValues(alpha: 0.16) : _green.withValues(alpha: 0.18);
    final fill = game.maxPlayers == 0 ? 0.0 : (game.players / game.maxPlayers).clamp(0.0, 1.0);

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 54 + bottom + 36),
          children: [
            Container(
              decoration: _cardDecoration(20),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // No venue photos yet, so the sport's icon stands in for the picture.
                  SizedBox(
                    height: 185,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [SportifyColors.navy, SportifyColors.blue],
                            ),
                          ),
                        ),
                        Positioned(
                          right: -10,
                          top: 10,
                          child: ExcludeSemantics(
                            child: Icon(sportIcon(game.sportSlug), size: 170, color: _cream.withValues(alpha: 0.10)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(15, 14, 15, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(child: _Tag(game.sportName.toUpperCase(), SportifyColors.blue, _cream)),
                            const SizedBox(width: 8),
                            _Tag(
                              'Public',
                              Colors.white.withValues(alpha: 0.09),
                              _cream.withValues(alpha: 0.68),
                              outlined: true,
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(color: statusTint, borderRadius: BorderRadius.circular(999)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    game.isFull ? 'Full' : 'Open',
                                    style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          game.title,
                          style: const TextStyle(
                            color: _cream,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        meta(Icons.location_on, game.venueName),
                        meta(Icons.calendar_today_outlined, formatStart(game.startsAt.toLocal())),
                        meta(
                          Icons.group,
                          '${game.players} of ${game.maxPlayers} players',
                          key: const Key('detail-count'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CardTitle('Players (${game.players}/${game.maxPlayers})'),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Stack(
                      children: [
                        Container(height: 6, color: Colors.white.withValues(alpha: 0.12)),
                        FractionallySizedBox(
                          widthFactor: fill,
                          child: Container(
                            height: 6,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(colors: [_green, Color(0xFF3FA561)]),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${game.players} / ${game.maxPlayers} spots filled',
                    style: TextStyle(
                      color: _cream.withValues(alpha: 0.68),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  people.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator(color: SportifyColors.lime)),
                    ),
                    error: (_, _) => Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Could not load the players.', style: TextStyle(color: _cream.withValues(alpha: 0.8))),
                        TextButton(
                          key: const Key('participants-retry'),
                          style: TextButton.styleFrom(foregroundColor: SportifyColors.lime),
                          onPressed: () => ref.invalidate(participantsProvider(game.id)),
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                    data: (list) => Column(
                      children: [
                        for (final p in list)
                          Padding(
                            key: Key('player-${p.id}'),
                            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                            child: Row(
                              children: [
                                _Avatar(name: p.displayName, size: 36, border: Colors.white.withValues(alpha: 0.12)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: _cream,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '@${p.username}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(color: _cream.withValues(alpha: 0.5), fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                if (p.id == game.hostId) _Tag('Host', _green.withValues(alpha: 0.14), _green),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Only the people in the game can read or write in its chat.
                  if (game.joined) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('detail-chat'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SportifyColors.lime,
                        side: BorderSide(color: SportifyColors.lime.withValues(alpha: 0.35)),
                        minimumSize: const Size.fromHeight(44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => GameChatPage(gameId: game.id, title: game.title),
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text('Game chat'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _cardDecoration(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _CardTitle('Host'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _Avatar(name: game.hostName, size: 44, border: _green),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              game.hostName,
                              key: const Key('detail-host'),
                              style: const TextStyle(color: _cream, fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Host',
                              style: TextStyle(
                                color: _cream.withValues(alpha: 0.58),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        Positioned(left: 16, right: 16, bottom: bottom, child: action),
      ],
    );
  }
}

class _CardTitle extends StatelessWidget {
  const _CardTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      color: _cream.withValues(alpha: 0.55),
      fontSize: 9.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 1,
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color, this.textColor, {this.outlined = false});

  final String text;
  final Color color;
  final Color textColor;
  final bool outlined;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
      border: outlined ? Border.all(color: Colors.white.withValues(alpha: 0.14)) : null,
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: textColor, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.3),
    ),
  );
}

/// There are no photos yet, so a person is a letter on the brand blue.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.size, required this.border});

  final String name;
  final double size;
  final Color border;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: SportifyColors.blue,
      border: Border.all(color: border, width: 2),
    ),
    child: Text(
      name.isEmpty ? '?' : name.characters.first.toUpperCase(),
      style: TextStyle(color: _cream, fontSize: size * 0.4, fontWeight: FontWeight.w800),
    ),
  );
}
