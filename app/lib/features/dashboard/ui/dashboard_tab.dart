import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/responsive.dart';
import '../../../core/sport_icon.dart';
import '../../../core/theme.dart';
import '../../chat/data/chat_models.dart';
import '../../chat/state/chat_controller.dart';
import '../../chat/ui/conversation_page.dart';
import '../../home/state/home_tab.dart';
import '../../open_play/data/open_play.dart';
import '../../open_play/state/open_play_controller.dart';
import '../../open_play/ui/create_open_play_page.dart';
import '../../open_play/ui/open_play_detail_page.dart';
import '../../profile/data/models.dart';
import '../../profile/state/profile_providers.dart';
import '../data/dashboard_logic.dart';
import '../state/dashboard_providers.dart';
import 'skeleton.dart';

// The navy of the cards, as in the Open Play list.
const _card = Color(0xFF0D2A4A);
const _cream = SportifyColors.cream;

/// The landing screen: a greeting, the two things people come to do, the next game, games worth joining,
/// and the people they matched with. Built for a thumb on a phone (every control is at least 48 points,
/// text can grow, nothing is a fixed height that clips), and it spreads into a grid on a tablet.
class DashboardTab extends ConsumerWidget {
  const DashboardTab({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    await Future.wait([
      ref.read(openPlayControllerProvider.notifier).reload(),
      ref.refresh(conversationsProvider.future).then((_) {}, onError: (_) {}),
      ref.refresh(mySportsProvider.future).then((_) {}, onError: (_) {}),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final profile = ref.watch(myProfileProvider).value;
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 600 ? 28.0 : 20.0;

    Widget section(int order, Widget child) => FadeSlideIn(
      delay: Duration(milliseconds: 70 * order),
      child: child,
    );

    return RefreshIndicator(
      onRefresh: () => _refresh(ref),
      child: ListView(
        // Pulling down works even when everything fits on the screen.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          _Hero(name: profile == null ? '' : profile.displayName, now: now),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: contentMaxWidth),
              child: Padding(
                padding: EdgeInsets.fromLTRB(side, 20, side, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    section(0, const _QuickActions()),
                    const SizedBox(height: 28),
                    section(1, _UpNext(now: now)),
                    const SizedBox(height: 28),
                    section(2, _Recommended(now: now, side: side)),
                    const SizedBox(height: 28),
                    section(3, _Matches(side: side)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------------------------------------------

class _Hero extends ConsumerWidget {
  const _Hero({required this.name, required this.now});

  final String name;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.paddingOf(context).top;
    final side = MediaQuery.sizeOf(context).width >= 600 ? 28.0 : 20.0;
    return Container(
      padding: EdgeInsets.fromLTRB(side, top + 18, side, 26),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [SportifyColors.navy, SportifyColors.blue],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: contentMaxWidth),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Hi, ${firstName(name)} 👋',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _cream, fontSize: 26, fontWeight: FontWeight.w800, height: 1.15),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      greetingLine(now),
                      style: TextStyle(color: _cream.withValues(alpha: 0.78), fontSize: 15, height: 1.3),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // A tap target of 48 points, as accessibility guidelines ask.
              Material(
                color: _cream.withValues(alpha: 0.14),
                shape: const CircleBorder(),
                child: IconButton(
                  key: const Key('dash-chat'),
                  tooltip: 'Open chats',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => ref.read(homeTabProvider.notifier).select(AppTab.chat),
                  icon: const Icon(Icons.chat_bubble_outline, color: _cream),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// The two things people come to do
// ---------------------------------------------------------------------------------------------------------------

class _QuickActions extends ConsumerWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void go(AppTab tab) => ref.read(homeTabProvider.notifier).select(tab);
    final find = _QuickCard(
      key: const Key('dash-find-game'),
      icon: Icons.event_available,
      title: 'Find a game',
      subtitle: 'Join one now',
      colors: const [SportifyColors.darkGreen, Color(0xFF0B5B3F)],
      onTap: () => go(AppTab.openPlay),
    );
    final partner = _QuickCard(
      key: const Key('dash-find-partner'),
      icon: Icons.style,
      title: 'Find a partner',
      subtitle: 'Swipe to match',
      colors: const [SportifyColors.blue, SportifyColors.navy],
      onTap: () => go(AppTab.swipe),
    );

    // Side by side when there is room, stacked when the screen is narrow or the text is large.
    return LayoutBuilder(
      builder: (context, box) {
        final stacked = box.maxWidth < 330 || MediaQuery.textScalerOf(context).scale(16) > 22;
        return stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [find, const SizedBox(height: 12), partner],
              )
            // IntrinsicHeight: both cards take the height of the taller one, inside a scrolling column.
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: find),
                    const SizedBox(width: 12),
                    Expanded(child: partner),
                  ],
                ),
              );
      },
    );
  }
}

class _QuickCard extends StatelessWidget {
  const _QuickCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(22);
    // The shadow belongs to the rounded box itself; on the ink layer it would be drawn as a rectangle.
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
        borderRadius: shape,
        boxShadow: [BoxShadow(color: colors.last.withValues(alpha: 0.28), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: shape,
        child: InkWell(
          onTap: onTap,
          borderRadius: shape,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: _cream.withValues(alpha: 0.16), shape: BoxShape.circle),
                  child: Icon(icon, color: _cream, size: 22),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: const TextStyle(color: _cream, fontSize: 17, fontWeight: FontWeight.w800, height: 1.2),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: _cream.withValues(alpha: 0.78), fontSize: 13)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Sections
// ---------------------------------------------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.actionKey, this.onAction});

  final String title;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            ),
          ),
          if (onAction != null)
            TextButton(
              key: actionKey,
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: onAction,
              child: const Text('See all'),
            ),
        ],
      ),
    );
  }
}

/// A calm box for "nothing here yet", with one thing to do about it.
class _EmptyBox extends StatelessWidget {
  const _EmptyBox({required this.icon, required this.title, required this.action});

  final IconData icon;
  final String title;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.14)),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(icon, size: 28, color: theme.colorScheme.primary),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 140),
            child: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          ),
          action,
        ],
      ),
    );
  }
}

// --- Up next ------------------------------------------------------------------------------------------------

class _UpNext extends ConsumerWidget {
  const _UpNext({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final games = ref.watch(openPlayControllerProvider.select((s) => s.games));
    final loading = ref.watch(openPlayControllerProvider.select((s) => s.loading && s.games.isEmpty));
    final next = nextGame(games, now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader('Up next'),
        if (loading)
          const Skeleton(height: 118, radius: 22)
        else if (next == null)
          _EmptyBox(
            icon: Icons.event_busy_outlined,
            title: 'No games coming up yet',
            action: FilledButton.tonal(
              key: const Key('dash-next-empty-action'),
              onPressed: () => ref.read(homeTabProvider.notifier).select(AppTab.openPlay),
              child: const Text('Find a game'),
            ),
          )
        else
          _NextGameCard(game: next, now: now),
      ],
    );
  }
}

class _NextGameCard extends StatelessWidget {
  const _NextGameCard({required this.game, required this.now});

  final OpenPlay game;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _card,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('dash-next-game'),
        onTap: () =>
            Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => OpenPlayDetailPage(gameId: game.id))),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: SportifyColors.blue, borderRadius: BorderRadius.circular(16)),
                child: Icon(sportIcon(game.sportSlug), color: _cream, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      startsIn(game.startsAt.toLocal(), now),
                      style: const TextStyle(color: SportifyColors.lime, fontWeight: FontWeight.w800, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      game.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _cream, fontSize: 18, fontWeight: FontWeight.w800, height: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${game.venueName} · ${game.players}/${game.maxPlayers} players',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _cream.withValues(alpha: 0.72), fontSize: 13),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: _cream.withValues(alpha: 0.6)),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Recommended -------------------------------------------------------------------------------------------

class _Recommended extends ConsumerWidget {
  const _Recommended({required this.now, required this.side});

  final DateTime now;
  final double side;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(openPlayControllerProvider);
    final mySports = <String>{for (final s in ref.watch(mySportsProvider).value ?? const <SportPick>[]) s.slug};
    final picks = recommended(state.games, mySports, now);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final width = MediaQuery.sizeOf(context).width;

    final Widget body;
    if (state.loading && state.games.isEmpty) {
      body = _layout(context, scale, width, [for (var i = 0; i < 3; i++) const _RecSkeleton()]);
    } else if (state.error != null && state.games.isEmpty) {
      body = _EmptyBox(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load games.',
        action: FilledButton.tonal(
          key: const Key('dash-games-retry'),
          onPressed: ref.read(openPlayControllerProvider.notifier).reload,
          child: const Text('Try again'),
        ),
      );
    } else if (picks.isEmpty) {
      body = _EmptyBox(
        icon: Icons.sports_outlined,
        title: 'No games to join right now',
        action: FilledButton.tonal(
          key: const Key('dash-host-game'),
          onPressed: () =>
              Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const CreateOpenPlayPage())),
          child: const Text('Host a game'),
        ),
      );
    } else {
      // In the sideways row the cards share one height; in a grid or a column each keeps its own.
      final inRow = width < 600 && scale <= 1.3;
      body = _layout(context, scale, width, [
        for (final g in picks)
          _RecCard(
            game: g,
            now: now,
            stretched: inRow,
            onJoin: () => ref.read(openPlayControllerProvider.notifier).join(g.id),
          ),
      ]);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          'Recommended for you',
          actionKey: const Key('dash-see-all-games'),
          onAction: () => ref.read(homeTabProvider.notifier).select(AppTab.openPlay),
        ),
        body,
      ],
    );
  }

  /// A swipeable row on a phone, where thumbs scroll sideways. A grid on a tablet, where a row would leave
  /// most of the screen empty, and a plain column when the text is large, because cards of a fixed height
  /// would clip it.
  Widget _layout(BuildContext context, double scale, double width, List<Widget> cards) {
    final inner = width - 2 * side;
    final grid = width >= 600;
    final column = scale > 1.3;

    if (grid || column) {
      final columns = column ? 1 : columnsFor(inner, minTile: 300);
      const gap = 12.0;
      final tile = (inner - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final c in cards) SizedBox(width: tile, child: c)],
      );
    }

    return _Carousel(
      side: side,
      itemWidth: (width * 0.8).clamp(240, 320).toDouble(),
      gap: 12,
      children: [for (final c in cards) c],
    );
  }
}

/// A row that scrolls sideways and runs to the screen edges, while the rest of the page keeps its margins,
/// so the next card peeks in and says there is more. Every item is as tall as the tallest, whatever the
/// text size, so nothing is clipped and no height has to be guessed.
class _Carousel extends StatelessWidget {
  const _Carousel({required this.side, required this.children, required this.gap, this.itemWidth});

  final double side;
  final List<Widget> children;
  final double gap;
  final double? itemWidth;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return OverflowBox(
      fit: OverflowBoxFit.deferToChild,
      minWidth: width,
      maxWidth: width,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: side),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(width: gap),
                itemWidth == null ? children[i] : SizedBox(width: itemWidth, child: children[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecCard extends StatelessWidget {
  const _RecCard({required this.game, required this.now, required this.onJoin, this.stretched = false});

  final OpenPlay game;
  final DateTime now;
  final VoidCallback onJoin;

  /// In a row of cards each is as tall as the tallest: the details stay on top, the join row sits at the bottom.
  final bool stretched;

  @override
  Widget build(BuildContext context) {
    final timeLabel = Text(
      startsIn(game.startsAt.toLocal(), now),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: const TextStyle(color: SportifyColors.lime, fontWeight: FontWeight.w800, fontSize: 12),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: SportifyColors.blue, borderRadius: BorderRadius.circular(12)),
              child: Icon(sportIcon(game.sportSlug), color: _cream, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                game.sportName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: _cream.withValues(alpha: 0.85), fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),
            // In a sideways row the time sits at the right, capped so a long date never takes the row from
            // the sport. In a column (large text, tablets) there is room, so it goes under the sport instead.
            if (stretched) ...[
              const SizedBox(width: 8),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 124), child: timeLabel),
            ],
          ],
        ),
        if (!stretched) Padding(padding: const EdgeInsets.only(top: 8), child: timeLabel),
        const SizedBox(height: 12),
        Text(
          game.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _cream, fontSize: 17, fontWeight: FontWeight.w800, height: 1.2),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Icon(Icons.location_on, size: 14, color: _cream.withValues(alpha: 0.6)),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                game.venueName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: _cream.withValues(alpha: 0.75), fontSize: 13),
              ),
            ),
          ],
        ),
      ],
    );

    final join = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${game.players}/${game.maxPlayers} players',
                style: TextStyle(color: _cream.withValues(alpha: 0.85), fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: game.players / game.maxPlayers,
                  minHeight: 6,
                  backgroundColor: _cream.withValues(alpha: 0.14),
                  color: SportifyColors.green,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        FilledButton(
          key: Key('rec-join-${game.id}'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(72, 44),
            backgroundColor: SportifyColors.darkGreen,
            foregroundColor: _cream,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: onJoin,
          child: const Text('Join'),
        ),
      ],
    );

    return Material(
      key: Key('rec-${game.id}'),
      color: _card,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => OpenPlayDetailPage(gameId: game.id))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: stretched ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: stretched ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [details, const SizedBox(height: 14), join],
          ),
        ),
      ),
    );
  }
}

class _RecSkeleton extends StatelessWidget {
  const _RecSkeleton();

  @override
  Widget build(BuildContext context) => const Skeleton(height: 190, radius: 22);
}

// --- Matches ------------------------------------------------------------------------------------------------

class _Matches extends ConsumerWidget {
  const _Matches({required this.side});

  final double side;

  Future<void> _open(BuildContext context, WidgetRef ref, Conversation c) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ConversationPage(otherId: c.otherId, name: c.displayName),
      ),
    );
    ref.invalidate(conversationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chats = ref.watch(conversationsProvider);
    final theme = Theme.of(context);

    final Widget body = chats.when(
      loading: () => SizedBox(
        height: 96,
        child: ListView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < 5; i++)
              const Padding(padding: EdgeInsets.only(right: 14), child: Skeleton(width: 64, height: 64, radius: 32)),
          ],
        ),
      ),
      error: (_, _) => _EmptyBox(
        icon: Icons.cloud_off_outlined,
        title: 'Could not load your matches.',
        action: TextButton(
          key: const Key('dash-matches-retry'),
          onPressed: () => ref.invalidate(conversationsProvider),
          child: const Text('Try again'),
        ),
      ),
      data: (list) => list.isEmpty
          ? _EmptyBox(
              icon: Icons.favorite_border,
              title: 'No matches yet',
              action: FilledButton.tonal(
                key: const Key('dash-find-people'),
                onPressed: () => ref.read(homeTabProvider.notifier).select(AppTab.swipe),
                child: const Text('Find people'),
              ),
            )
          : _Carousel(
              side: side,
              gap: 10,
              children: [for (final c in list) _MatchAvatar(chat: c, onTap: () => _open(context, ref, c))],
            ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          'Your matches',
          actionKey: const Key('dash-see-all-matches'),
          onAction: () => ref.read(homeTabProvider.notifier).select(AppTab.chat),
        ),
        DefaultTextStyle(style: theme.textTheme.bodyMedium!, child: body),
      ],
    );
  }
}

class _MatchAvatar extends StatelessWidget {
  const _MatchAvatar({required this.chat, required this.onTap});

  final Conversation chat;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Chat with ${chat.displayName}',
      child: InkWell(
        key: Key('match-${chat.otherId}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 76,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: SportifyColors.lime),
                  child: CircleAvatar(
                    radius: 29,
                    backgroundColor: SportifyColors.navy,
                    child: Text(
                      chat.displayName.characters.first.toUpperCase(),
                      style: const TextStyle(color: _cream, fontWeight: FontWeight.w800, fontSize: 22),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  chat.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
