import 'package:flutter/widgets.dart';

/// One body point as a pose detector reports it: where it is in the picture, from 0 to 1 across and down, and how
/// sure the detector is that it is really there (0 to 1).
class Landmark {
  const Landmark(this.x, this.y, {this.visibility = 1});

  final double x;
  final double y;
  final double visibility;
}

/// The side of the body that faces the camera, which is all a squat seen from the side needs. Any point can be
/// missing when the detector could not find it.
class Pose {
  const Pose({this.shoulder, this.hip, this.knee, this.ankle, this.toe});

  final Landmark? shoulder;
  final Landmark? hip;
  final Landmark? knee;
  final Landmark? ankle;

  /// The tip of the foot.
  final Landmark? toe;
}

/// The camera or the detector cannot be used: no permission, no camera, or it failed to start.
class PoseDetectorException implements Exception {
  const PoseDetectorException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Finds a pose in the camera picture. The coach only knows this interface, so the detector can be swapped (ML Kit
/// today, MediaPipe through a platform channel if its frame rate or accuracy is not enough) without touching it.
abstract interface class PoseDetector {
  /// One event per picture: the pose, or null when nobody is in view.
  Stream<Pose?> get poses;

  /// Whether the picture on screen is a mirror image (a front camera is), so a drawing laid over it must flip too.
  bool get mirrored;

  /// Width over height of the picture as shown on a phone held upright. Only meaningful after [start].
  double get previewAspectRatio;

  /// The live picture to show. Only meaningful after [start].
  Widget buildPreview(BuildContext context);

  /// Starts the camera and the detection. Throws [PoseDetectorException] with something a person can read.
  Future<void> start();

  /// Stops both and lets go of the camera.
  Future<void> stop();
}
