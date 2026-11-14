import 'package:flutter/material.dart';

import '../../../core/sport_icon.dart';
import '../../../core/theme.dart';
import '../data/open_play.dart';

// The navy card of the Open Play list: a header with the sport and where, then the details.
const _card = Color(0xFF0D2A4A);
const _soft = Color(0xFFF6F8EC); // cream, used at several opacities on the navy

/// One game in the list. The whole card opens the game; the button joins it.
class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.game, required this.isMine, required this.onJoin, required this.onOpen});

  final OpenPlay game;

  /// Whether I host this game.
  final bool isMine;
  final VoidCallback onJoin;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _soft.withValues(alpha: 0.13)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('open-${game.id}'),
          onTap: onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(game: game, isMine: isMine),
              _Body(game: game, isMine: isMine, onJoin: onJoin),
            ],
          ),
        ),
      ),
    );
  }
}

/// No venue photos yet, so the sport's icon stands in for the picture.
class _Header extends StatelessWidget {
  const _Header({required this.game, required this.isMine});

  final OpenPlay game;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 158,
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
            top: 0,
            child: ExcludeSemantics(
              child: Icon(sportIcon(game.sportSlug), size: 150, color: _soft.withValues(alpha: 0.10)),
            ),
          ),
          // Darkens the bottom so the venue stays readable.
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00001232), Color(0x00001232), Color(0xCC001232)],
                stops: [0, 0.5, 1],
              ),
            ),
          ),
          if (isMine)
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: SportifyColors.lime, borderRadius: BorderRadius.circular(6)),
                child: const Text(
                  'YOURS',
                  style: TextStyle(
                    color: SportifyColors.navy,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Row(
              children: [
                Icon(Icons.location_on, size: 11, color: _soft.withValues(alpha: 0.92)),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    game.venueName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: _soft.withValues(alpha: 0.92), fontSize: 11, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.game, required this.isMine, required this.onJoin});

  final OpenPlay game;
  final bool isMine;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    Widget meta(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 12, color: _soft.withValues(alpha: 0.55)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _soft.withValues(alpha: 0.80), fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(child: _SportTag(game.sportName.toUpperCase())),
              const Spacer(),
              _StatusBadge(full: game.isFull),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            game.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _soft,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.3,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          meta(Icons.calendar_today_outlined, formatStart(game.startsAt.toLocal())),
          meta(Icons.person_outline, game.hostName),
          const SizedBox(height: 12),
          // A Wrap, not a Row: with large text the button drops to its own line instead of overflowing.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                _PlayersPill(players: game.players, max: game.maxPlayers),
                _Action(game: game, isMine: isMine, onJoin: onJoin),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SportTag extends StatelessWidget {
  const _SportTag(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: SportifyColors.blue, borderRadius: BorderRadius.circular(6)),
    child: Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: _soft, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.2),
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.full});

  final bool full;

  @override
  Widget build(BuildContext context) {
    final color = full ? const Color(0xFFF87171) : SportifyColors.green;
    final dot = full ? const Color(0xFFEF4444) : SportifyColors.green;
    final tint = full ? const Color(0xFFEF4444).withValues(alpha: 0.16) : SportifyColors.green.withValues(alpha: 0.18);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Text(
            full ? 'Full' : 'Open',
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _PlayersPill extends StatelessWidget {
  const _PlayersPill({required this.players, required this.max});

  final int players;
  final int max;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$players of $max players',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: _soft.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.group, size: 12, color: _soft.withValues(alpha: 0.55)),
          const SizedBox(width: 5),
          Text(
            '$players/$max',
            style: TextStyle(color: _soft.withValues(alpha: 0.88), fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}

/// Join for a game I can take a slot in; otherwise a label that says why not.
class _Action extends StatelessWidget {
  const _Action({required this.game, required this.isMine, required this.onJoin});

  final OpenPlay game;
  final bool isMine;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final canJoin = !isMine && !game.joined && !game.isFull;
    final lime = SportifyColors.lime;
    final green = SportifyColors.green;
    final (String label, Color fg, BoxDecoration deco) = isMine
        ? (
            'Manage',
            lime,
            BoxDecoration(
              color: lime.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: lime.withValues(alpha: 0.28)),
            ),
          )
        : game.joined
        ? (
            'Joined',
            green,
            BoxDecoration(
              color: green.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: green.withValues(alpha: 0.28)),
            ),
          )
        : game.isFull
        ? (
            'Full',
            _soft.withValues(alpha: 0.40),
            BoxDecoration(
              color: _soft.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _soft.withValues(alpha: 0.16)),
            ),
          )
        : (
            'Join',
            _soft,
            BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [SportifyColors.green, SportifyColors.darkGreen],
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: SportifyColors.darkGreen.withValues(alpha: 0.30),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
          );

    return DecoratedBox(
      decoration: deco,
      child: FilledButton(
        key: Key('join-${game.id}'),
        onPressed: canJoin ? onJoin : null,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: fg,
          disabledForegroundColor: fg,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, 31),
          // The button looks 31 tall; the touch area around it is the usual 48.
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, letterSpacing: 0.1),
        ),
        child: Text(label),
      ),
    );
  }
}
