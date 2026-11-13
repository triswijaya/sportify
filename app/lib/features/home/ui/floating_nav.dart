import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme.dart';

/// The places on the bar, left to right.
enum NavItem { aiTrainer, swipe, dashboard, socials, profile }

/// The floating pill at the bottom: a blue bar with a soft coloured glow that slides under the chosen item.
class FloatingNav extends StatelessWidget {
  const FloatingNav({super.key, required this.selected, required this.onSelect, required this.initial});

  final NavItem selected;
  final ValueChanged<NavItem> onSelect;

  /// The first letter of my name, shown in the profile circle until there is a photo.
  final String initial;

  static const _barHeight = 68.0;
  static const _inset = 4.0;

  @override
  Widget build(BuildContext context) {
    final bottom = math.max(32.0, MediaQuery.paddingOf(context).bottom);
    final width = math.min(MediaQuery.sizeOf(context).width - 40, 360.0);
    final itemWidth = (width - 2 * _inset) / NavItem.values.length;
    final glowLeft = _inset + itemWidth * (selected.index + 0.5) - 60;

    // Like the dashboard, the bar keeps its shape when text is enlarged.
    final media = MediaQuery.of(context);
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      child: MediaQuery(
        data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
        child: Center(
          child: Semantics(
            container: true,
            label: 'Main navigation',
            child: Container(
              width: width,
              height: _barHeight,
              decoration: BoxDecoration(
                color: SportifyColors.blue,
                borderRadius: BorderRadius.circular(28),
                boxShadow: const [BoxShadow(color: Color(0x8C000000), blurRadius: 32, offset: Offset(0, 8))],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 380),
                    curve: const Cubic(0.4, 0, 0.2, 1),
                    left: glowLeft,
                    top: (_barHeight - 100) / 2,
                    width: 100,
                    height: 100,
                    child: const IgnorePointer(child: _Glow()),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 1,
                    child: ColoredBox(color: Colors.white.withValues(alpha: 0.07)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _inset),
                    child: Row(
                      children: [
                        for (final item in NavItem.values)
                          Expanded(
                            child: _Item(
                              item: item,
                              active: item == selected,
                              initial: initial,
                              onTap: () => onSelect(item),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow();

  @override
  Widget build(BuildContext context) => ImageFiltered(
    imageFilter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
    child: Opacity(
      opacity: 0.9,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // Four hard-edged quarters. A CSS conic gradient starts at 12 o'clock, a sweep gradient at 3.
          gradient: SweepGradient(
            transform: GradientRotation(-120 * math.pi / 180),
            colors: [
              SportifyColors.darkGreen,
              SportifyColors.darkGreen,
              SportifyColors.lime,
              SportifyColors.lime,
              SportifyColors.green,
              SportifyColors.green,
              SportifyColors.darkGreen,
              SportifyColors.darkGreen,
            ],
            stops: [0, 0.25, 0.25, 0.5, 0.5, 0.75, 0.75, 1],
          ),
        ),
      ),
    ),
  );
}

class _Item extends StatelessWidget {
  const _Item({required this.item, required this.active, required this.initial, required this.onTap});

  final NavItem item;
  final bool active;
  final String initial;
  final VoidCallback onTap;

  static const _labels = {
    NavItem.aiTrainer: 'AI Trainer',
    NavItem.swipe: 'Swipe',
    NavItem.dashboard: 'Dashboard',
    NavItem.socials: 'Socials',
    NavItem.profile: 'Profile',
  };

  @override
  Widget build(BuildContext context) {
    final label = _labels[item]!;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        key: Key('nav-${item.name}'),
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(width: 28, height: 28, child: OverflowBox(maxWidth: 40, maxHeight: 40, child: _icon())),
              const SizedBox(height: 4),
              // A wider font (Inter on Android) shrinks the label to fit its slot instead of being cut off.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    height: 1,
                    color: active ? SportifyColors.cream : Colors.white.withValues(alpha: 0.35),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _icon() {
    if (item == NavItem.profile) {
      return Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: SportifyColors.navy,
          border: Border.all(color: active ? Colors.white : Colors.transparent, width: 2),
          boxShadow: active ? [BoxShadow(color: Colors.white.withValues(alpha: 0.35), spreadRadius: 2)] : null,
        ),
        child: Text(
          initial,
          style: const TextStyle(color: SportifyColors.lime, fontWeight: FontWeight.w800, fontSize: 14),
        ),
      );
    }
    final name = switch (item) {
      NavItem.aiTrainer => 'aitrainer',
      NavItem.swipe => 'swipe',
      NavItem.dashboard => 'dashboard',
      NavItem.socials => 'socials',
      NavItem.profile => '',
    };
    // Sizes and offsets as designed: the socials mark is drawn larger when idle, and sits lower.
    final size = switch (item) {
      NavItem.dashboard => 26.0,
      NavItem.socials => active ? 23.0 : 33.0,
      _ => 22.0,
    };
    final drop = item == NavItem.socials ? (active ? 3.0 : 6.0) : 0.0;
    return Padding(
      padding: EdgeInsets.only(top: drop),
      child: Image.asset(
        'assets/images/navbar/${name}_${active ? 'act' : 'deact'}.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        opacity: AlwaysStoppedAnimation(active ? 1 : 0.25),
      ),
    );
  }
}
