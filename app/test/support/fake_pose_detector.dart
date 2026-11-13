import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sportify/features/ai_trainer/data/pose.dart';

/// Stands in for the camera and the pose model: the test (or the preview) pushes poses and reads what was asked.
class FakePoseDetector implements PoseDetector {
  FakePoseDetector({this.startError});

  final _controller = StreamController<Pose?>.broadcast();

  /// Thrown by [start] when set.
  PoseDetectorException? startError;
  int starts = 0;
  int stops = 0;

  @override
  bool mirrored = true;

  @override
  double previewAspectRatio = 3 / 4;

  @override
  Stream<Pose?> get poses => _controller.stream;

  void emit(Pose? pose) => _controller.add(pose);

  @override
  Widget buildPreview(BuildContext context) => const ColoredBox(color: Color(0xFF123456), key: Key('fake-preview'));

  @override
  Future<void> start() async {
    starts++;
    if (startError != null) throw startError!;
  }

  @override
  Future<void> stop() async => stops++;
}
