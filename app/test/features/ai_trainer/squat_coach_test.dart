import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/ai_trainer/data/pose.dart';
import 'package:sportify/features/ai_trainer/data/squat_coach.dart';

/// A person seen from the side facing right, with the shin upright, a knee bent to [knee] degrees and the back
/// leaning [back] degrees from vertical. Built from the angles, so a test says what a body does, not where its
/// points are.
Pose bodyAt({required double knee, double back = 30, double visibility = 1, double toeX = 0.58}) {
  const thigh = 0.25, trunk = 0.3;
  final ankle = Landmark(0.5, 0.9, visibility: visibility);
  final kneePoint = Landmark(0.5, 0.7, visibility: visibility);
  final radians = knee * math.pi / 180;
  final hip = Landmark(
    kneePoint.x - thigh * math.sin(radians),
    kneePoint.y + thigh * math.cos(radians),
    visibility: visibility,
  );
  final lean = back * math.pi / 180;
  final shoulder = Landmark(hip.x + trunk * math.sin(lean), hip.y - trunk * math.cos(lean), visibility: visibility);
  return Pose(shoulder: shoulder, hip: hip, knee: kneePoint, ankle: ankle, toe: Landmark(toeX, 0.9));
}

/// Knee angles of one squat: stand, go down, hold, come up, stand.
List<double> squat({double low = 85, int down = 25, int hold = 8, int up = 25}) => [
  for (var i = 0; i < 15; i++) 170,
  for (var i = 1; i <= down; i++) 170 + (low - 170) * i / down,
  for (var i = 0; i < hold; i++) low,
  for (var i = 1; i <= up; i++) low + (170 - low) * i / up,
  for (var i = 0; i < 12; i++) 170,
];

/// Plays angles through a coach and returns every finished rep and the last frame. The back leans [back] degrees
/// while the knee is moving, and [standingBack] when standing (a person stands ready before they lean into a squat).
({List<SquatRep> reps, SquatFrame last}) play(
  SquatCoach coach,
  Iterable<double> knees, {
  double back = 30,
  double standingBack = 30,
  double toeX = 0.58,
}) {
  final reps = <SquatRep>[];
  late SquatFrame last;
  for (final k in knees) {
    last = coach.update(bodyAt(knee: k, back: k >= 168 ? standingBack : back, toeX: toeX));
    if (last.rep != null) reps.add(last.rep!);
  }
  return (reps: reps, last: last);
}

void main() {
  group('the angles', () {
    test('a right angle is 90 and a straight line is 180', () {
      expect(angleBetween(const Landmark(0, 1), const Landmark(0, 0), const Landmark(1, 0)), closeTo(90, 1e-9));
      expect(angleBetween(const Landmark(-1, 0), const Landmark(0, 0), const Landmark(1, 0)), closeTo(180, 1e-9));
    });

    test('two points on the same spot give 0 instead of failing', () {
      expect(angleBetween(const Landmark(0, 0), const Landmark(0, 0), const Landmark(1, 1)), 0);
    });

    test('vertical is 0 and flat is 90, whichever way it leans', () {
      expect(angleFromVertical(const Landmark(0, 0), const Landmark(0, 1)), closeTo(0, 1e-9));
      expect(angleFromVertical(const Landmark(0, 0), const Landmark(1, 0)), closeTo(90, 1e-9));
      expect(angleFromVertical(const Landmark(1, 1), const Landmark(0, 0)), closeTo(45, 1e-9));
    });

    test('the invented body has the angles it was built with', () {
      final p = bodyAt(knee: 100, back: 25);
      expect(angleBetween(p.hip!, p.knee!, p.ankle!), closeTo(100, 1e-6));
      expect(angleFromVertical(p.shoulder!, p.hip!), closeTo(25, 1e-6));
    });
  });

  group('counting', () {
    test('one good squat is one correct rep, and says so on the picture it ends', () {
      final coach = SquatCoach();
      final result = play(coach, squat());

      expect(result.reps, hasLength(1));
      expect(result.reps.single.correct, isTrue);
      expect(result.reps.single.reachedDepth, isTrue);
      expect(result.last.correctReps, 1);
      expect(result.last.incorrectReps, 0);
      expect(result.last.totalReps, 1);
    });

    test('three squats in a row are three reps', () {
      final coach = SquatCoach();
      final result = play(coach, [...squat(), ...squat(), ...squat()]);

      expect(result.reps.map((r) => r.correct), [true, true, true]);
      expect(result.last.correctReps, 3);
    });

    test('a dip that never gets low is a rep that does not count, and says why', () {
      final coach = SquatCoach();
      final result = play(coach, squat(low: 130));

      expect(result.reps, hasLength(1));
      expect(result.reps.single.correct, isFalse);
      expect(result.reps.single.reachedDepth, isFalse);
      expect(result.reps.single.mistakes, contains('Did not reach full squat depth'));
      expect(result.last.incorrectReps, 1);
    });

    test('standing still, with the jitter of a real detector, is no rep', () {
      final coach = SquatCoach();
      final rng = math.Random(7);
      final result = play(coach, [for (var i = 0; i < 300; i++) 170 + (rng.nextDouble() - 0.5) * 6]);

      expect(result.reps, isEmpty);
      expect(result.last.phase, SquatPhase.ready);
    });

    test('a small wobble of the knee while standing is no rep', () {
      final coach = SquatCoach();
      final result = play(coach, [
        for (var i = 0; i < 20; i++) 170,
        for (var i = 0; i < 6; i++) 160,
        for (var i = 0; i < 20; i++) 170,
      ]);
      expect(result.reps, isEmpty);
    });

    test('nothing counts before the person has stood ready for a moment', () {
      final coach = SquatCoach();
      final result = play(coach, [for (var i = 1; i <= 25; i++) 170 + (85 - 170) * i / 25]);
      expect(result.reps, isEmpty);
      expect(result.last.phase, SquatPhase.waiting);
    });

    test('reset forgets the reps and starts the wait again', () {
      final coach = SquatCoach();
      play(coach, squat());
      coach.reset();
      final frame = coach.update(bodyAt(knee: 170));

      expect(frame.totalReps, 0);
      expect(frame.phase, SquatPhase.waiting);
    });
  });

  group('losing the person', () {
    test('nobody in view asks to step into the frame and drops a rep in progress', () {
      final coach = SquatCoach();
      final knees = squat();
      // Down to the bottom, then the person leaves the picture and comes back standing.
      for (final k in knees.take(15 + 25 + 4)) {
        coach.update(bodyAt(knee: k));
      }
      final gone = coach.update(null);
      expect(gone.feedback, contains('frame'));
      expect(gone.phase, SquatPhase.waiting);
      expect(gone.kneeAngle, isNull);

      final result = play(coach, [for (var i = 0; i < 40; i++) 170]);
      expect(result.reps, isEmpty);
      expect(result.last.totalReps, 0);
    });

    test('points the detector is unsure of are not trusted', () {
      final coach = SquatCoach();
      final frame = coach.update(bodyAt(knee: 170, visibility: 0.4));
      expect(frame.phase, SquatPhase.waiting);
      expect(frame.kneeAngle, isNull);
    });

    test('a missing point is not trusted either', () {
      final coach = SquatCoach();
      final p = bodyAt(knee: 170);
      final frame = coach.update(Pose(shoulder: p.shoulder, hip: p.hip, knee: p.knee));
      expect(frame.kneeAngle, isNull);
    });
  });

  group('form', () {
    test('leaning far forward is a mistake, but one mistake alone does not spoil a rep', () {
      final coach = SquatCoach();
      final result = play(coach, squat(), back: 55);

      expect(result.reps.single.mistakes, contains('Too much forward lean'));
      expect(result.reps.single.correct, isTrue);
    });

    test('two mistakes in one rep spoil it', () {
      final coach = SquatCoach();
      // Far forward lean, and the toes well behind the knee.
      final result = play(coach, squat(), back: 55, toeX: 0.4);

      expect(result.reps.single.correct, isFalse);
      expect(result.reps.single.mistakes, containsAll(['Too much forward lean', 'Knee over toe']));
    });

    test('going lower than a knee should say so at the bottom', () {
      final coach = SquatCoach();
      final feedback = <String>[];
      for (final k in squat(low: 40)) {
        feedback.add(coach.update(bodyAt(knee: k)).feedback);
      }
      expect(feedback, contains('Too deep, come up just a little'));
    });

    test('a good squat is coached on the way down and praised at the bottom', () {
      final coach = SquatCoach();
      final feedback = <String>[];
      for (final k in squat()) {
        feedback.add(coach.update(bodyAt(knee: k)).feedback);
      }
      expect(
        feedback,
        containsAll(['Ready, begin your squat', 'Keep going, lower your hips more', 'Perfect depth, great squat']),
      );
    });

    test('a knee in front of the toes is called out', () {
      final coach = SquatCoach();
      final feedback = <String>[];
      for (final k in squat()) {
        feedback.add(coach.update(bodyAt(knee: k, toeX: 0.4)).feedback);
      }
      expect(feedback, contains('Knee past the toes, sit back more'));
    });

    test('and when the person faces left, the other way round', () {
      final coach = SquatCoach();
      final feedback = <String>[];
      for (final k in squat()) {
        final p = bodyAt(knee: k);
        // Mirror the picture: the same body facing left, with the toes behind the knee (to its right).
        Landmark flip(Landmark? l) => Landmark(1 - l!.x, l.y);
        final mirrored = Pose(
          shoulder: flip(p.shoulder),
          hip: flip(p.hip),
          knee: flip(p.knee),
          ankle: flip(p.ankle),
          toe: const Landmark(0.6, 0.9),
        );
        feedback.add(coach.update(mirrored).feedback);
      }
      expect(feedback, contains('Knee past the toes, sit back more'));
    });

    test('leaning too far while standing ready asks to stand tall', () {
      final coach = SquatCoach();
      late SquatFrame frame;
      for (var i = 0; i < 20; i++) {
        frame = coach.update(bodyAt(knee: 170, back: 25));
      }
      expect(frame.phase, SquatPhase.ready);
      for (var i = 0; i < 40; i++) {
        frame = coach.update(bodyAt(knee: 170, back: 55));
      }
      expect(frame.feedback, contains('Stand tall'));
    });
  });
}
