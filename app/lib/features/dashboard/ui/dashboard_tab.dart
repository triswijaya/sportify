import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/snack.dart';
import '../../auth/state/auth_providers.dart';
import '../../chat/state/chat_controller.dart';
import '../../home/state/home_tab.dart';
import '../../open_play/data/open_play.dart';
import '../../open_play/state/open_play_controller.dart';
import '../../open_play/ui/open_play_detail_page.dart';
import '../../profile/data/models.dart';
import '../../profile/state/profile_providers.dart';
import '../../venues/state/venue_providers.dart';
import '../../venues/ui/venues_section.dart';
import '../data/dashboard_logic.dart';
import '../state/dashboard_providers.dart';

// The dashboard's own palette: navy page, cream cards, lime for small actions.
const _navy = Color(0xFF001F3E);
const _cream = Color(0xFFF6F8EC);
const _lime = Color(0xFFDBE64C);
const _green = Color(0xFF74C465);
const _darkGreen = Color(0xFF00804C);
const _blue = Color(0xFF1E4990);

/// The dashboard stays a phone-width column up to this width, and spreads into a grid above it.
const _phoneMax = 560.0;
const _wideMax = 1040.0;

/// Whether the screen has room for the grid: a tablet, or a phone on its side with room to spare.
bool isWide(double width) => width >= 700;

/// The landing screen: a greeting, the two ways in (open play, venues), and games to join.
/// Sizes follow the design in points. Text is held to 130% so cards of a fixed height keep their shape.
class DashboardTab extends ConsumerWidget {
  const DashboardTab({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    await Future.wait([
      ref.read(openPlayControllerProvider.notifier).reload(),
      ref.refresh(conversationsProvider.future).then((_) {}, onError: (_) {}),
      ref.refresh(mySportsProvider.future).then((_) {}, onError: (_) {}),
      ref.refresh(venuesProvider.future).then((_) {}, onError: (_) {}),
    ]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = MediaQuery.of(context);
    final now = ref.watch(nowProvider).value ?? DateTime.now();
    final name = ref.watch(myProfileProvider.select((p) => p.value?.displayName)) ?? '';
    final hasChats = ref.watch(conversationsProvider.select((c) => c.value?.isNotEmpty ?? false));

    return MediaQuery(
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: ColoredBox(
          color: _navy,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isWide(media.size.width) ? _wideMax : _phoneMax),
              child: RefreshIndicator(
                onRefresh: () => _refresh(ref),
                color: _darkGreen,
                child: ListView(
                  // Pulling down works even when everything fits on the screen.
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  children: [
                    _Header(name: name, unread: hasChats),
                    const _Features(),
                    _SectionHeader(
                      'Rekomendasi Untukmu',
                      actionKey: const Key('dash-see-all-games'),
                      onAction: () => ref.read(homeTabProvider.notifier).select(AppTab.openPlay),
                    ),
                    _Recommended(now: now),
                    const SizedBox(height: 22),
                    const _SectionHeader('Venue Pilihan'),
                    const VenuesSection(),
                    // Room under the floating bar.
                    const SizedBox(height: 110),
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

// ---------------------------------------------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------------------------------------------

class _Header extends ConsumerWidget {
  const _Header({required this.name, required this.unread});

  final String name;
  final bool unread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final top = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, math.max(top - 4, 40), 20, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Hi, ${firstName(name)} \u{1F44B}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _cream,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Siap bergerak hari ini?',
                  style: TextStyle(color: _cream.withValues(alpha: 0.5), fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              children: [
                _RoundButton(
                  key: const Key('dash-chat'),
                  tooltip: 'Chat',
                  icon: Icons.chat_bubble_outline,
                  dot: unread,
                  onTap: () => ref.read(homeTabProvider.notifier).select(AppTab.chat),
                ),
                const SizedBox(width: 8),
                _RoundButton(
                  key: const Key('dash-bell'),
                  tooltip: 'Notifikasi',
                  icon: Icons.notifications_none,
                  onTap: () => showNotice(context, 'Belum ada notifikasi.'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.tooltip, required this.icon, required this.onTap, this.dot = false});

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(12);
    return Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      child: Material(
        color: _cream.withValues(alpha: 0.07),
        shape: RoundedRectangleBorder(
          borderRadius: shape,
          side: BorderSide(color: _cream.withValues(alpha: 0.12)),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: shape,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 18, color: _cream),
                if (dot)
                  Positioned(
                    top: 8,
                    right: 9,
                    child: Container(
                      key: const Key('dash-chat-dot'),
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444),
                        shape: BoxShape.circle,
                        border: Border.all(color: _navy, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// The two ways in
// ---------------------------------------------------------------------------------------------------------------

class _Features extends ConsumerWidget {
  const _Features();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: _FeatureCard(
              key: const Key('dash-find-game'),
              image: 'assets/images/dashboard/openplay.png',
              base: const Color(0xFF002A14),
              fade: const [Color(0x00001F3E), Color(0x00001F3E), Color(0xE6001400)],
              pill: 'Open Play',
              pillColor: _green,
              title: 'Cari Sesi\nTerbuka',
              subtitle: 'Gabung sekarang',
              onTap: () => ref.read(homeTabProvider.notifier).select(AppTab.openPlay),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: _FeatureCard(
              key: const Key('dash-venues'),
              image: 'assets/images/dashboard/venue.png',
              base: const Color(0xFF001232),
              fade: const [Color(0x00001F3E), Color(0x00001F3E), Color(0xED000A32)],
              pill: 'Venue Booking',
              pillColor: _lime,
              title: 'Pesan\nLapangan',
              subtitle: 'Venue terbaik',
              onTap: () => showNotice(context, 'Pesan lapangan segera hadir.'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    super.key,
    required this.image,
    required this.base,
    required this.fade,
    required this.pill,
    required this.pillColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String image;
  final Color base;
  final List<Color> fade;
  final String pill;
  final Color pillColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${title.replaceAll('\n', ' ')}. $subtitle',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 172,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: base),
              Image.asset(image, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: fade,
                    stops: const [0, 0.25, 1],
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: pillColor, borderRadius: BorderRadius.circular(6)),
                  child: Text(
                    pill.toUpperCase(),
                    style: const TextStyle(color: _navy, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.8),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(13, 12, 13, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: _cream,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                          letterSpacing: -0.2,
                          shadows: [Shadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 1))],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(color: _lime, fontSize: 10.5, fontWeight: FontWeight.w600, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: onTap),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Recommendations
// ---------------------------------------------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.actionKey, this.onAction});

  final String title;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: const TextStyle(color: _cream, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.2),
              ),
            ),
          ),
          if (onAction != null)
            InkWell(
              key: actionKey,
              onTap: onAction,
              child: const Padding(
                // A taller tap area than the 12 point text, without moving it.
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Lihat semua →',
                  style: TextStyle(color: _lime, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Recommended extends ConsumerWidget {
  const _Recommended({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(openPlayControllerProvider);
    final me = ref.watch(currentUserIdProvider);
    final mySports = <String>{for (final s in ref.watch(mySportsProvider).value ?? const <SportPick>[]) s.slug};
    final picks = recommended(state.games, mySports, now);

    Widget note(String text, {Widget? action}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          Text(text, style: TextStyle(color: _cream.withValues(alpha: 0.45), fontSize: 13)),
          ?action,
        ],
      ),
    );

    if (state.loading && state.games.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Container(
          height: 186,
          decoration: BoxDecoration(color: _cream.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(18)),
        ),
      );
    }
    if (state.error != null && state.games.isEmpty) {
      return note(
        'Tidak bisa memuat sesi.',
        action: TextButton(
          key: const Key('dash-games-retry'),
          onPressed: ref.read(openPlayControllerProvider.notifier).reload,
          style: TextButton.styleFrom(foregroundColor: _lime),
          child: const Text('Coba lagi'),
        ),
      );
    }
    if (picks.isEmpty) return note('Belum ada sesi terbuka di kotamu.');

    final screen = MediaQuery.sizeOf(context).width;
    if (isWide(screen)) {
      // Room for a grid: every game is in view and nothing has to be swiped sideways.
      final inner = math.min(screen, _wideMax) - 40;
      final columns = inner >= 900 ? 3 : 2;
      final cardWidth = (inner - 12 * (columns - 1)) / columns;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final g in picks)
              SizedBox(
                width: cardWidth,
                child: _RecCard(
                  game: g,
                  mine: g.hostId == me,
                  onJoin: () => ref.read(openPlayControllerProvider.notifier).join(g.id),
                ),
              ),
          ],
        ),
      );
    }

    final width = screen.clamp(0, _phoneMax).toDouble();
    final cardWidth = (width - 80).clamp(240, 338).toDouble();
    return Stack(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 0, 0, 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final g in picks) ...[
                SizedBox(
                  width: cardWidth,
                  child: _RecCard(
                    game: g,
                    mine: g.hostId == me,
                    onJoin: () => ref.read(openPlayControllerProvider.notifier).join(g.id),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              // Clearance so the fade does not cover the last card.
              const SizedBox(width: 40),
            ],
          ),
        ),
        // The fade at the right edge says there is more.
        Positioned(
          top: 0,
          right: 0,
          bottom: 0,
          width: 52,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerRight,
                  end: Alignment.centerLeft,
                  colors: [_navy, _navy.withValues(alpha: 0)],
                  stops: const [0.2, 1],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RecCard extends StatelessWidget {
  const _RecCard({required this.game, required this.mine, required this.onJoin});

  final OpenPlay game;
  final bool mine;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final avatars = game.players.clamp(1, 3);
    final extra = game.players - 3;
    final full = game.isFull;

    Widget meta(IconData icon, Color color, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _navy.withValues(alpha: 0.62), fontSize: 11.5, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );

    return Container(
      key: Key('rec-${game.id}'),
      decoration: BoxDecoration(
        color: _cream,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: _navy.withValues(alpha: 0.22), blurRadius: 24, offset: const Offset(0, 6))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () =>
              Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => OpenPlayDetailPage(gameId: game.id))),
          child: Stack(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 10, 0),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 108),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  game.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _navy,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  game.sportName.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _blue,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                meta(Icons.calendar_today_outlined, _blue, formatEvent(game.startsAt.toLocal())),
                                meta(Icons.location_on, _darkGreen, game.venueName),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Image.asset(
                            'assets/images/illustrations/ill1.png',
                            width: 90,
                            height: 108,
                            fit: BoxFit.contain,
                            alignment: Alignment.bottomCenter,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => const SizedBox(width: 90),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.fromLTRB(16, 9, 14, 13),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: _navy.withValues(alpha: 0.10))),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Shrinks as a whole on a narrow card rather than overflowing.
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              children: [
                                _Avatars(gameId: game.id, count: avatars, extra: extra),
                                Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: Text(
                                    '${game.players}/${game.maxPlayers}',
                                    style: const TextStyle(color: _blue, fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        _CardAction(game: game, mine: mine, onJoin: onJoin),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 14,
                right: 13,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: full ? _blue : _green, borderRadius: BorderRadius.circular(20)),
                  child: Text(
                    full ? 'FULL' : 'OPEN',
                    style: TextStyle(
                      color: full ? _cream : _navy,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Overlapping round photos and a "+N" bubble. They are sample photos, not the players' own.
class _Avatars extends StatelessWidget {
  const _Avatars({required this.gameId, required this.count, required this.extra});

  final String gameId;
  final int count;
  final int extra;

  @override
  Widget build(BuildContext context) {
    Widget disc(Widget child) => Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _cream, width: 2),
      ),
      child: ClipOval(child: child),
    );

    return ExcludeSemantics(
      child: Row(
        children: [
          // Each photo is 28 wide but takes 19: the next one overlaps it by 9.
          SizedBox(
            width: count * 19 + 9,
            height: 28,
            child: Stack(
              children: [
                for (var i = 0; i < count; i++)
                  Positioned(
                    left: i * 19.0,
                    child: disc(
                      Image.asset(
                        'assets/images/avatars/${sampleAvatar(gameId, i)}.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(color: _blue),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (extra > 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: disc(
                ColoredBox(
                  color: _navy.withValues(alpha: 0.10),
                  child: Center(
                    child: Text(
                      '+$extra',
                      style: const TextStyle(color: _blue, fontSize: 9, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Manage for my own game, Joined for one I am in, Join for the rest.
class _CardAction extends StatelessWidget {
  const _CardAction({required this.game, required this.mine, required this.onJoin});

  final OpenPlay game;
  final bool mine;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    const text = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.3);
    final (String label, Decoration deco, Color fg, EdgeInsets pad) = mine
        ? (
            'Manage',
            BoxDecoration(
              color: _blue,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [BoxShadow(color: _blue.withValues(alpha: 0.30), blurRadius: 12, offset: const Offset(0, 4))],
            ),
            _cream,
            const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          )
        : game.joined
        ? (
            'Joined ✓',
            BoxDecoration(
              color: _darkGreen.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: _darkGreen.withValues(alpha: 0.28), width: 1.5),
            ),
            _darkGreen,
            const EdgeInsets.symmetric(horizontal: 18, vertical: 8.5),
          )
        : (
            'Join',
            BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_green, _darkGreen],
              ),
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(color: _darkGreen.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 6)),
              ],
            ),
            _cream,
            const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          );

    final pill = Container(
      key: Key('rec-join-${game.id}'),
      padding: pad,
      decoration: deco,
      child: Text(label, style: text.copyWith(color: fg)),
    );
    final canJoin = !mine && !game.joined;
    // Only Join acts here; the others fall through to the card, which opens the game.
    return canJoin ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: onJoin, child: pill) : pill;
  }
}
