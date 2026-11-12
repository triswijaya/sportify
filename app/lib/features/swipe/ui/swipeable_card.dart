import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../data/candidate.dart';

/// Lets buttons send the active card away with the same animation as a drag. It is
/// not a GlobalKey on purpose: a GlobalKey that moves from the card that just left to
/// the next one would carry the old card's flung-away state over to it.
class SwipeableCardController {
  _SwipeableCardState? _active;

  /// Sends the active card off the screen. Does nothing when no card is active.
  Future<void> fling(SwipeChoice choice) async => _active?.fling(choice);
}

/// A card that follows the finger, tilts as it moves, and either flies off (a
/// swipe) or springs back. Drag it past [_commitFraction] of its width, or flick
/// it fast, to commit; [SwipeableCardController.fling] does the same from a button.
///
/// Every card in the deck is one of these, each with its own key; only the one with
/// [enabled] set (the top card) reacts. That way a card keeps its own state when it
/// moves up to the top.
class SwipeableCard extends StatefulWidget {
  const SwipeableCard({
    super.key,
    required this.child,
    required this.onSwiped,
    this.enabled = true,
    this.controller,
  });

  final Widget child;

  /// Called once the card has left the screen.
  final ValueChanged<SwipeChoice> onSwiped;

  /// Only the top card of the deck is enabled.
  final bool enabled;

  /// The enabled card registers itself here.
  final SwipeableCardController? controller;

  @override
  State<SwipeableCard> createState() => _SwipeableCardState();
}

class _SwipeableCardState extends State<SwipeableCard> with SingleTickerProviderStateMixin {
  static const _commitFraction = 0.28; // of the card's width
  static const _flickSpeed = 800.0; // pixels per second
  static final _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 420, ratio: 0.8);

  // 0 is where the animation starts and 1 where it ends; the card position is a
  // straight line between _from and _to, so a spring can overshoot past 1.
  late final AnimationController _anim = AnimationController.unbounded(vsync: this)..addListener(_onTick);

  Offset _offset = Offset.zero;
  Offset _from = Offset.zero;
  Offset _to = Offset.zero;
  double _width = 1;
  bool _leaving = false;
  bool _pastThreshold = false;

  void _onTick() => setState(() => _offset = Offset.lerp(_from, _to, _anim.value)!);

  @override
  void initState() {
    super.initState();
    _register(widget);
  }

  @override
  void didUpdateWidget(SwipeableCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) _unregister(oldWidget);
    _register(widget);
    if (!widget.enabled && !_leaving) _pastThreshold = false;
  }

  void _register(SwipeableCard w) {
    if (w.enabled) w.controller?._active = this;
  }

  // Only clears the controller if it still points at this card; the next card may
  // already have registered itself.
  void _unregister(SwipeableCard w) {
    if (identical(w.controller?._active, this)) w.controller!._active = null;
  }

  @override
  void dispose() {
    _unregister(widget);
    _anim.dispose();
    super.dispose();
  }

  // Haptics are a nicety on a real phone; never let a missing platform break a swipe.
  void _haptic(Future<void> Function() feedback) => unawaited(feedback().catchError((Object _) {}));

  /// Sends the card off the screen to the right (like) or left (pass), then reports it.
  Future<void> fling(SwipeChoice choice, {double velocityY = 0}) async {
    if (_leaving || !widget.enabled) return;
    _leaving = true;
    _haptic(HapticFeedback.mediumImpact);

    final direction = choice == SwipeChoice.like ? 1.0 : -1.0;
    _from = _offset;
    // From a button the card has not moved yet, so lift it a little as it goes.
    _to = Offset(direction * _width * 1.5, _offset.dy + velocityY * 0.12 - (_offset.dx == 0 ? 60 : 0));
    _anim.value = 0;
    await _anim.animateTo(1, duration: const Duration(milliseconds: 260), curve: Curves.easeIn);
    if (!mounted) return;
    widget.onSwiped(choice);

    // Normally the deck drops this card in the next frame and this widget is gone. If it
    // is still here, the swipe was undone before the screen could update (the server
    // refused at once), so bring the card back instead of leaving it flung away.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _leaving = false;
      _pastThreshold = false;
      unawaited(_snapBack());
    });
  }

  Future<void> _snapBack() {
    _from = _offset;
    _to = Offset.zero;
    _anim.value = 0;
    return _anim.animateWith(SpringSimulation(_spring, 0, 1, 0));
  }

  void _onPanStart(DragStartDetails details) {
    if (widget.enabled && !_leaving) _anim.stop();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_leaving || !widget.enabled) return;
    setState(() => _offset += details.delta);
    final past = _offset.dx.abs() > _width * _commitFraction;
    if (past != _pastThreshold) {
      _pastThreshold = past;
      if (past) _haptic(HapticFeedback.selectionClick);
    }
  }

  void _onPanEnd(DragEndDetails details) {
    if (_leaving || !widget.enabled) return;
    final velocity = details.velocity.pixelsPerSecond;
    final far = _offset.dx.abs() > _width * _commitFraction;
    final flick = velocity.dx.abs() > _flickSpeed && _offset.dx != 0 && velocity.dx.sign == _offset.dx.sign;
    if (far || flick) {
      unawaited(fling(_offset.dx > 0 ? SwipeChoice.like : SwipeChoice.pass, velocityY: velocity.dy));
    } else {
      _pastThreshold = false;
      unawaited(_snapBack());
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      _width = constraints.maxWidth;
      // -1 (fully towards pass) to 1 (fully towards like); the stamps fade in with it.
      final progress = (_offset.dx / (_width * _commitFraction)).clamp(-1.0, 1.0);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        child: Transform.translate(
          offset: _offset,
          child: Transform.rotate(
            angle: _offset.dx / _width * 0.3,
            alignment: Alignment.bottomCenter,
            child: Stack(
              fit: StackFit.expand,
              children: [
                widget.child,
                Positioned(
                  top: 44,
                  left: 24,
                  child: _Stamp(text: 'LIKE', color: const Color(0xFF74C465), opacity: progress, angle: -0.262),
                ),
                Positioned(
                  top: 44,
                  right: 24,
                  child: _Stamp(text: 'NOPE', color: const Color(0xFFEF4444), opacity: -progress, angle: 0.262),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.text, required this.color, required this.opacity, required this.angle});

  final String text;
  final Color color;
  final double opacity;
  final double angle;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.rotate(
          angle: angle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 4),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 2),
            ),
          ),
        ),
      ),
    );
  }
}
