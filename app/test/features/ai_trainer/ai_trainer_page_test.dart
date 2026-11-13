import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/ai_trainer/data/pose.dart';
import 'package:sportify/features/ai_trainer/state/pose_providers.dart';
import 'package:sportify/features/ai_trainer/ui/ai_trainer_page.dart';

import '../../support/fake_pose_detector.dart';

Pose bodyAt(double knee, {double back = 30}) {
  const thigh = 0.25, trunk = 0.3;
  const ankle = Landmark(0.5, 0.9), kneePoint = Landmark(0.5, 0.7);
  final r = knee * math.pi / 180;
  final hip = Landmark(0.5 - thigh * math.sin(r), 0.7 + thigh * math.cos(r));
  final l = back * math.pi / 180;
  return Pose(
    shoulder: Landmark(hip.x + trunk * math.sin(l), hip.y - trunk * math.cos(l)),
    hip: hip,
    knee: kneePoint,
    ankle: ankle,
    toe: const Landmark(0.58, 0.9),
  );
}

void main() {
  late FakePoseDetector detector;

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [poseDetectorFactoryProvider.overrideWithValue(() => detector)],
        child: const MaterialApp(home: AiTrainerPage()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Sends one picture and lets it reach the page: the stream delivers after the current frame, so idle first.
  Future<void> feed(WidgetTester tester, Pose? pose) async {
    detector.emit(pose);
    await tester.idle();
    await tester.pump();
  }

  Future<void> play(WidgetTester tester, Iterable<double> knees) async {
    for (final k in knees) {
      await feed(tester, bodyAt(k));
    }
  }

  setUp(() => detector = FakePoseDetector());

  testWidgets('starts the camera, shows the picture, and asks the person to get in frame', (tester) async {
    await pumpPage(tester);

    expect(detector.starts, 1);
    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
    await feed(tester, null);
    expect(find.text('Step into the frame, side on'), findsOneWidget);
  });

  testWidgets('counts a squat and says so', (tester) async {
    await pumpPage(tester);
    await play(tester, [
      for (var i = 0; i < 15; i++) 170,
      for (var i = 1; i <= 25; i++) 170 + (85 - 170) * i / 25,
      for (var i = 0; i < 8; i++) 85,
      for (var i = 1; i <= 25; i++) 85 + (170 - 85) * i / 25,
      for (var i = 0; i < 12; i++) 170,
    ]);

    expect(tester.widget<Text>(find.byKey(const Key('coach-correct'))).data, '1');
    expect(tester.widget<Text>(find.byKey(const Key('coach-incorrect'))).data, '0');
  });

  testWidgets('shows what to fix while squatting and which part it is', (tester) async {
    await pumpPage(tester);
    await play(tester, [for (var i = 0; i < 15; i++) 170]);
    expect(find.text('Ready, begin your squat'), findsOneWidget);
    expect(find.text('READY'), findsOneWidget);

    // Part of the way down: low enough to have left the ready pose, not yet at the bottom.
    await play(tester, [for (var i = 1; i <= 16; i++) 170 + (85 - 170) * i / 25]);
    expect(find.text('DESCENDING'), findsOneWidget);
  });

  testWidgets('reset clears the count and the message', (tester) async {
    await pumpPage(tester);
    await play(tester, [for (var i = 0; i < 15; i++) 170]);
    expect(find.byKey(const Key('coach-feedback')), findsOneWidget);

    await tester.tap(find.byKey(const Key('coach-reset')));
    await tester.pump();
    expect(find.byKey(const Key('coach-feedback')), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('coach-correct'))).data, '0');
  });

  testWidgets('a camera that cannot start says why and Try again starts it', (tester) async {
    detector = FakePoseDetector(startError: const PoseDetectorException('Allow the camera to use the AI coach.'));
    await pumpPage(tester);

    expect(find.text('Allow the camera to use the AI coach.'), findsOneWidget);
    expect(find.byKey(const Key('fake-preview')), findsNothing);

    detector.startError = null;
    await tester.tap(find.byKey(const Key('coach-retry')));
    await tester.pumpAndSettle();
    expect(detector.starts, 2);
    expect(find.byKey(const Key('fake-preview')), findsOneWidget);
    expect(find.byKey(const Key('coach-problem')), findsNothing);
  });

  testWidgets('leaving the page lets go of the camera', (tester) async {
    await pumpPage(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(detector.stops, 1);
  });
}
