import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/ml_kit_pose_detector.dart';
import '../data/pose.dart';

/// Makes the detector for one session. A function, not an instance, because every session opens and closes the
/// camera for itself. Tests and the preview replace it with one that plays a scripted body.
final poseDetectorFactoryProvider = Provider<PoseDetector Function()>((ref) => MlKitPoseDetector.new);
