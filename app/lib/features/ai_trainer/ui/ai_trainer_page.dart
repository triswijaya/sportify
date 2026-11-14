import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../data/pose.dart';
import '../data/squat_coach.dart';
import '../state/pose_providers.dart';

const _cream = SportifyColors.cream;

/// The AI coach for one move, the squat: the camera, the person's outline over it, what to fix, and the count.
/// The phone is propped up and the person stands side on.
class AiTrainerPage extends ConsumerStatefulWidget {
  const AiTrainerPage({super.key});

  @override
  ConsumerState<AiTrainerPage> createState() => _AiTrainerPageState();
}

class _AiTrainerPageState extends ConsumerState<AiTrainerPage> {
  late final PoseDetector _detector = ref.read(poseDetectorFactoryProvider)();
  final _coach = SquatCoach();
  StreamSubscription<Pose?>? _subscription;
  SquatFrame? _frame;
  Pose? _pose;
  String? _problem;
  bool _starting = true;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _problem = null;
    });
    try {
      await _detector.start();
      if (!mounted) return;
      await _subscription?.cancel();
      _subscription = _detector.poses.listen((pose) {
        // The coach decides what the picture means; the page only shows it.
        final frame = _coach.update(pose);
        if (mounted) {
          setState(() {
            _pose = pose;
            _frame = frame;
          });
        }
      });
      setState(() => _starting = false);
    } on PoseDetectorException catch (e) {
      if (mounted) {
        setState(() {
          _starting = false;
          _problem = e.message;
        });
      }
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    unawaited(_detector.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final frame = _frame;

    return MediaQuery(
      // Fixed-size controls: keep their shape when text is enlarged.
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.3)),
      child: Scaffold(
        backgroundColor: SportifyColors.navy,
        // On a tablet the picture stays a phone's size, in the middle, instead of stretching across the window.
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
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
                            key: const Key('coach-back'),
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: const Text(
                                'Proper Squat',
                                style: TextStyle(
                                  color: _cream,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            Text(
                              'Real-time AI form analysis',
                              style: TextStyle(color: _cream.withValues(alpha: 0.5), fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: ColoredBox(
                        color: const Color(0xFF0D2A4A),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (_problem != null)
                              _Problem(message: _problem!, onRetry: _start)
                            else if (_starting)
                              const Center(child: CircularProgressIndicator(color: SportifyColors.lime))
                            else ...[
                              // The picture keeps its shape and fills the box, cropped at the edges if need be.
                              FittedBox(
                                fit: BoxFit.cover,
                                clipBehavior: Clip.hardEdge,
                                child: SizedBox(
                                  width: 1000,
                                  height: 1000 / _detector.previewAspectRatio,
                                  child: _detector.buildPreview(context),
                                ),
                              ),
                              if (_pose != null)
                                CustomPaint(
                                  painter: _SkeletonPainter(
                                    _pose!,
                                    mirrored: _detector.mirrored,
                                    severity: frame?.severity,
                                  ),
                                ),
                            ],
                            if (frame != null && _problem == null)
                              Positioned(left: 12, right: 12, top: 12, child: _Feedback(frame: frame)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, math.max(media.padding.bottom, 16) + 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: _Count(label: 'Correct', value: frame?.correctReps ?? 0, color: SportifyColors.green),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Count(
                          label: 'Incorrect',
                          value: frame?.incorrectReps ?? 0,
                          color: const Color(0xFFF87171),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _ResetButton(
                        onTap: () => setState(() {
                          _coach.reset();
                          _frame = null;
                        }),
                      ),
                    ],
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

class _Problem extends StatelessWidget {
  const _Problem({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.videocam_off_outlined, size: 48, color: SportifyColors.lime),
          const SizedBox(height: 14),
          Text(
            message,
            key: const Key('coach-problem'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _cream, fontSize: 15),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('coach-retry'),
            style: FilledButton.styleFrom(backgroundColor: SportifyColors.lime, foregroundColor: SportifyColors.navy),
            onPressed: onRetry,
            child: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

/// What the coach says now, coloured by how it is going, and which part of the squat it is.
class _Feedback extends StatelessWidget {
  const _Feedback({required this.frame});

  final SquatFrame frame;

  @override
  Widget build(BuildContext context) {
    final color = switch (frame.severity) {
      Severity.good => SportifyColors.green,
      Severity.warn => const Color(0xFFFBBF24),
      Severity.bad => const Color(0xFFF87171),
      Severity.neutral => _cream,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: SportifyColors.navy.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              frame.feedback,
              key: const Key('coach-feedback'),
              style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _phaseLabel(frame.phase),
            key: const Key('coach-phase'),
            style: TextStyle(
              color: _cream.withValues(alpha: 0.6),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  static String _phaseLabel(SquatPhase p) => switch (p) {
    SquatPhase.waiting => 'WAITING',
    SquatPhase.ready => 'READY',
    SquatPhase.descend => 'DESCENDING',
    SquatPhase.bottom => 'BOTTOM',
    SquatPhase.ascend => 'ASCENDING',
    SquatPhase.standing => 'STANDING',
  };
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label: $value',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0D2A4A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.13)),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            key: Key('coach-${label.toLowerCase()}'),
            style: TextStyle(color: color, fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: _cream.withValues(alpha: 0.5),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    ),
  );
}

class _ResetButton extends StatelessWidget {
  const _ResetButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Reset the count',
    excludeSemantics: true,
    child: Material(
      color: Colors.white.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: InkWell(
        key: const Key('coach-reset'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: const SizedBox(width: 56, height: 62, child: Icon(Icons.restart_alt, color: _cream)),
      ),
    ),
  );
}

/// The four joints of the side facing the camera, joined, with a dot on each.
class _SkeletonPainter extends CustomPainter {
  const _SkeletonPainter(this.pose, {required this.mirrored, required this.severity});

  final Pose pose;
  final bool mirrored;
  final Severity? severity;

  @override
  void paint(Canvas canvas, Size size) {
    Offset? at(Landmark? l) {
      if (l == null || l.visibility < 0.5) return null;
      final x = mirrored ? 1 - l.x : l.x;
      return Offset(x * size.width, l.y * size.height);
    }

    final color = switch (severity) {
      Severity.bad => const Color(0xFFF87171),
      Severity.warn => const Color(0xFFFBBF24),
      _ => SportifyColors.lime,
    };
    final line = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final dot = Paint()..color = _cream;
    final points = [pose.shoulder, pose.hip, pose.knee, pose.ankle, pose.toe].map(at).toList();
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i], b = points[i + 1];
      if (a != null && b != null) canvas.drawLine(a, b, line);
    }
    for (final p in points) {
      if (p != null) canvas.drawCircle(p, 6, dot);
    }
  }

  @override
  bool shouldRepaint(_SkeletonPainter old) => old.pose != pose || old.mirrored != mirrored || old.severity != severity;
}
