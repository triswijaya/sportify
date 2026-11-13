import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/popups.dart';
import '../../../core/snack.dart';
import '../../../core/theme.dart';
import '../../auth/state/auth_providers.dart';
import '../../profile/state/profile_providers.dart';
import '../data/open_play.dart';
import '../state/open_play_controller.dart';
import 'create_open_play_page.dart';
import 'game_card.dart';
import 'open_play_detail_page.dart';

/// Games anyone can join, soonest first.
class OpenPlayTab extends ConsumerStatefulWidget {
  const OpenPlayTab({super.key});

  @override
  ConsumerState<OpenPlayTab> createState() => _OpenPlayTabState();
}

const _fieldFill = Color(0xFF0D2A4A);
final _cream = SportifyColors.cream;

class _OpenPlayTabState extends ConsumerState<OpenPlayTab> {
  bool _yoursOpen = true;

  Future<void> _openFilter() {
    final controller = ref.read(openPlayControllerProvider.notifier);
    final current = ref.read(openPlayControllerProvider).sport;
    return showDarkSheet<void>(
      context: context,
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

  Future<void> _create() async {
    final created = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const CreateOpenPlayPage()));
    if (created == true && mounted) showNotice(context, 'Game created.');
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(openPlayControllerProvider);
    final controller = ref.read(openPlayControllerProvider.notifier);
    final visible = s.visible(DateTime.now());
    final me = ref.watch(currentUserIdProvider);
    final media = MediaQuery.of(context);
    final safeBottom = math.max(32.0, media.padding.bottom);

    ref.listen(openPlayControllerProvider.select((s) => s.message), (_, text) {
      if (text != null) showNotice(context, text);
    });

    GameCard cardFor(OpenPlay game) => GameCard(
      game: game,
      isMine: game.hostId == me,
      onJoin: () => controller.join(game.id),
      onOpen: () =>
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OpenPlayDetailPage(gameId: game.id))),
    );

    final others = [
      for (final g in visible)
        if (g.hostId != me) g,
    ];
    final yours = [
      for (final g in visible)
        if (g.hostId == me) g,
    ];

    final Widget body;
    if (s.games.isEmpty && s.loading) {
      body = const Center(child: CircularProgressIndicator(color: SportifyColors.lime));
    } else if (s.games.isEmpty && s.error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s.error!, style: TextStyle(color: _cream)),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('open-play-retry'),
              style: FilledButton.styleFrom(backgroundColor: SportifyColors.lime, foregroundColor: SportifyColors.navy),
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
        color: SportifyColors.darkGreen,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 130),
          children: [
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 100),
                child: Center(
                  child: Text(
                    s.games.isEmpty ? 'No games coming up.' : 'No games match.',
                    style: TextStyle(color: _cream.withValues(alpha: 0.8), fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            if (others.isNotEmpty) ...[
              _SectionLabel('Other sessions', others.length),
              for (final g in others) cardFor(g),
            ],
            if (yours.isNotEmpty) ...[
              _SectionLabel(
                'Your sessions',
                yours.length,
                open: _yoursOpen,
                onToggle: () => setState(() => _yoursOpen = !_yoursOpen),
              ),
              if (_yoursOpen)
                for (final g in yours) cardFor(g),
            ],
          ],
        ),
      );
    }

    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: ColoredBox(
        color: SportifyColors.navy,
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(20, math.max(media.padding.top - 4, 40), 20, 16),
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
                                'Open Play',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _cream,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  height: 1.1,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              'Join games. Stay active.',
                              style: TextStyle(color: _cream.withValues(alpha: 0.65), fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: _CircleButton(
                          key: const Key('open-play-bell'),
                          tooltip: 'Notifikasi',
                          icon: Icons.notifications_none,
                          onTap: () => showNotice(context, 'Belum ada notifikasi.'),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('open-play-search'),
                          onChanged: controller.setQuery,
                          textInputAction: TextInputAction.search,
                          style: TextStyle(color: _cream, fontSize: 13, fontWeight: FontWeight.w500),
                          cursorColor: SportifyColors.lime,
                          decoration: InputDecoration(
                            hintText: 'Search games, venue, or sport...',
                            hintStyle: TextStyle(color: _cream.withValues(alpha: 0.48), fontSize: 13),
                            filled: true,
                            fillColor: _fieldFill,
                            prefixIcon: Icon(Icons.search, size: 16, color: _cream.withValues(alpha: 0.62)),
                            prefixIconConstraints: const BoxConstraints(minWidth: 42),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                            constraints: const BoxConstraints(minHeight: 46, maxHeight: 46),
                            border: _fieldBorder(),
                            enabledBorder: _fieldBorder(),
                            focusedBorder: _fieldBorder(SportifyColors.lime.withValues(alpha: 0.6)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Semantics(
                        button: true,
                        label: 'Filter',
                        excludeSemantics: true,
                        child: Material(
                          color: _fieldFill,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                          ),
                          child: InkWell(
                            key: const Key('open-play-filter'),
                            onTap: _openFilter,
                            borderRadius: BorderRadius.circular(14),
                            child: SizedBox(
                              width: 46,
                              height: 46,
                              child: Center(
                                child: Badge(
                                  isLabelVisible: s.sport != null,
                                  backgroundColor: SportifyColors.lime,
                                  child: Icon(Icons.tune, size: 18, color: _cream.withValues(alpha: 0.8)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
                  child: Row(
                    children: [
                      for (final f in GameFilter.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _Chip(
                            key: Key('chip-${f.name}'),
                            label: f.label,
                            selected: s.filter == f,
                            onTap: () => controller.setFilter(f),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(child: body),
              ],
            ),
            Positioned(
              right: 18,
              bottom: safeBottom + 86,
              child: Semantics(
                button: true,
                label: 'Create a game',
                excludeSemantics: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: SportifyColors.lime.withValues(alpha: 0.4),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Material(
                    color: SportifyColors.lime,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      key: const Key('open-play-create'),
                      onTap: _create,
                      borderRadius: BorderRadius.circular(16),
                      child: const SizedBox(
                        width: 50,
                        height: 50,
                        child: Icon(Icons.add, size: 26, color: SportifyColors.navy),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

OutlineInputBorder _fieldBorder([Color? color]) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(14),
  borderSide: BorderSide(color: color ?? Colors.white.withValues(alpha: 0.14)),
);

class _CircleButton extends StatelessWidget {
  const _CircleButton({super.key, required this.tooltip, required this.icon, required this.onTap});

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    excludeSemantics: true,
    child: Material(
      color: Colors.white.withValues(alpha: 0.07),
      shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(width: 42, height: 42, child: Icon(icon, size: 19, color: SportifyColors.cream)),
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: selected ? SportifyColors.lime : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: selected ? Colors.transparent : Colors.white.withValues(alpha: 0.22)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? SportifyColors.navy : SportifyColors.cream.withValues(alpha: 0.8),
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ),
    ),
  );
}

/// "OTHER SESSIONS" with a count; with [onToggle] it folds the cards under it.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, this.count, {this.open = true, this.onToggle});

  final String text;
  final int count;
  final bool open;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final label = Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              color: SportifyColors.cream.withValues(alpha: 0.68),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
        ),
        if (onToggle != null) ...[
          Icon(
            open ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
            size: 16,
            color: SportifyColors.cream.withValues(alpha: 0.68),
          ),
          const SizedBox(width: 6),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              color: SportifyColors.cream.withValues(alpha: 0.62),
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: onToggle == null
          ? label
          : InkWell(
              onTap: onToggle,
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: label),
            ),
    );
  }
}
