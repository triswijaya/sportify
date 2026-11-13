import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter/widgets.dart' hide Image;
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart' as ml;

import 'pose.dart';

/// [PoseDetector] on the phone's camera and Google ML Kit's pose model, which runs on the device: no picture leaves
/// the phone. It looks at one picture at a time and drops the ones that arrive while it is busy, so it never falls
/// behind the camera.
class MlKitPoseDetector implements PoseDetector {
  MlKitPoseDetector();

  final _poses = StreamController<Pose?>.broadcast();
  final _detector = ml.PoseDetector(options: ml.PoseDetectorOptions(mode: ml.PoseDetectionMode.stream));
  CameraController? _camera;
  CameraDescription? _description;
  bool _busy = false;
  bool _stopped = true;

  @override
  Stream<Pose?> get poses => _poses.stream;

  @override
  bool get mirrored => _description?.lensDirection == CameraLensDirection.front;

  @override
  double get previewAspectRatio => _camera?.value.aspectRatio ?? 3 / 4;

  @override
  Widget buildPreview(BuildContext context) {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return const SizedBox.shrink();
    return CameraPreview(camera);
  }

  @override
  Future<void> start() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw const PoseDetectorException('This phone has no camera.');
      // The front camera: the person stands where they can see themselves, with the phone propped up side on.
      _description = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final camera = CameraController(
        _description!,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      _camera = camera;
      await camera.initialize();
      _stopped = false;
      await camera.startImageStream(_onImage);
    } on PoseDetectorException {
      await stop();
      rethrow;
    } on CameraException catch (e) {
      await stop();
      final denied = e.code.toLowerCase().contains('permission') || e.code.toLowerCase().contains('denied');
      throw PoseDetectorException(
        denied ? 'Allow the camera to use the AI coach.' : 'Could not start the camera. Try again.',
      );
    } on Exception {
      // No plugin for this platform, a camera another app holds, and so on: nothing a person can fix by name.
      await stop();
      throw const PoseDetectorException('Could not start the camera. Try again.');
    }
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    final camera = _camera;
    _camera = null;
    if (camera != null) {
      if (camera.value.isStreamingImages) await camera.stopImageStream().catchError((_) {});
      await camera.dispose();
    }
  }

  /// Lets go of everything for good, including the model.
  Future<void> dispose() async {
    await stop();
    await _detector.close();
    await _poses.close();
  }

  Future<void> _onImage(CameraImage image) async {
    if (_busy || _stopped) return;
    _busy = true;
    try {
      final input = _inputImage(image);
      if (input == null) return;
      final found = await _detector.processImage(input);
      if (_stopped || _poses.isClosed) return;
      _poses.add(found.isEmpty ? null : _sideFacingCamera(found.first, input.metadata!));
    } finally {
      _busy = false;
    }
  }

  static const _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  InputImage? _inputImage(CameraImage image) {
    final camera = _description;
    final controller = _camera;
    if (camera == null || controller == null) return null;

    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(camera.sensorOrientation);
    } else {
      var compensation = _orientations[controller.value.deviceOrientation] ?? 0;
      compensation = camera.lensDirection == CameraLensDirection.front
          ? (camera.sensorOrientation + compensation) % 360
          : (camera.sensorOrientation - compensation + 360) % 360;
      rotation = InputImageRotationValue.fromRawValue(compensation);
    }
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    final expected = Platform.isAndroid ? InputImageFormat.nv21 : InputImageFormat.bgra8888;
    if (rotation == null || format != expected || image.planes.length != 1) return null;

    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format!,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  /// Picks the left or the right side, whichever the detector is surer of, and turns pixels into 0 to 1.
  Pose _sideFacingCamera(ml.Pose found, InputImageMetadata meta) {
    // A picture turned a quarter has its width and height swapped by the time the detector reports points.
    final turned =
        meta.rotation == InputImageRotation.rotation90deg || meta.rotation == InputImageRotation.rotation270deg;
    final width = turned ? meta.size.height : meta.size.width;
    final height = turned ? meta.size.width : meta.size.height;

    Landmark? at(ml.PoseLandmarkType type) {
      final l = found.landmarks[type];
      return l == null ? null : Landmark(l.x / width, l.y / height, visibility: l.likelihood);
    }

    double sureness(List<Landmark?> side) => side.fold<double>(0, (sum, l) => sum + (l?.visibility ?? 0)) / side.length;

    final left = [
      at(ml.PoseLandmarkType.leftShoulder),
      at(ml.PoseLandmarkType.leftHip),
      at(ml.PoseLandmarkType.leftKnee),
      at(ml.PoseLandmarkType.leftAnkle),
      at(ml.PoseLandmarkType.leftFootIndex),
    ];
    final right = [
      at(ml.PoseLandmarkType.rightShoulder),
      at(ml.PoseLandmarkType.rightHip),
      at(ml.PoseLandmarkType.rightKnee),
      at(ml.PoseLandmarkType.rightAnkle),
      at(ml.PoseLandmarkType.rightFootIndex),
    ];
    final side = sureness(left.take(4).toList()) >= sureness(right.take(4).toList()) ? left : right;
    return Pose(shoulder: side[0], hip: side[1], knee: side[2], ankle: side[3], toe: side[4]);
  }
}
