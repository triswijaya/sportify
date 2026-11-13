import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sportify/features/ai_trainer/data/pose.dart';

/// A pose detector with no camera: an invented person doing squats over and over, for looking at the coach on a
/// simulator that has no camera. Start the preview with `--dart-define=SCRIPTED_POSE=true`.
class ScriptedPoseDetector implements PoseDetector {
  final _controller = StreamController<Pose?>.broadcast();
  Timer? _timer;
  var _frame = 0;

  @override
  bool get mirrored => false;

  @override
  double get previewAspectRatio => 3 / 4;

  @override
  Stream<Pose?> get poses => _controller.stream;

  @override
  Widget buildPreview(BuildContext context) => const ColoredBox(color: Color(0xFF1B3A5C));

  @override
  Future<void> start() async {
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) => _controller.add(_body(_frame++)));
  }

  @override
  Future<void> stop() async => _timer?.cancel();

  /// One squat is 110 pictures: stand, down, hold, up, stand.
  Pose _body(int frame) {
    final t = frame % 110;
    final knee = switch (t) {
      < 25 => 170.0,
      < 50 => 170 + (85 - 170) * (t - 24) / 25,
      < 60 => 85.0,
      < 85 => 85 + (170 - 85) * (t - 59) / 25,
      _ => 170.0,
    };
    const thigh = 0.18, trunk = 0.22;
    final r = knee * math.pi / 180;
    final hip = Landmark(0.5 - thigh * math.sin(r), 0.55 + thigh * math.cos(r));
    final lean = 30 * math.pi / 180;
    return Pose(
      shoulder: Landmark(hip.x + trunk * math.sin(lean), hip.y - trunk * math.cos(lean)),
      hip: hip,
      knee: const Landmark(0.5, 0.55),
      ankle: const Landmark(0.5, 0.75),
      toe: const Landmark(0.58, 0.75),
    );
  }
}
