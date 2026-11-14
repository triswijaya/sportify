// Writes the sample squat clips in test/fixtures/squat_clips/. Run from app/: dart run tool/make_sample_squat_clips.dart
//
// These clips are invented: a stick body whose joint angles are scripted, plus a little detector noise. They show
// that the evaluation works and pin the coach's behaviour on known movements. They say nothing about accuracy on
// real people; that needs clips recorded on a phone (see docs/squat-evaluation.md).
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

const fps = 30;

/// Knee angles of one squat: stand, go down, hold, come up, stand.
List<double> squat({double low = 85, int down = 25, int hold = 8, int up = 25}) => [
  for (var i = 0; i < 15; i++) 170,
  for (var i = 1; i <= down; i++) 170 + (low - 170) * i / down,
  for (var i = 0; i < hold; i++) low,
  for (var i = 1; i <= up; i++) low + (170 - low) * i / up,
  for (var i = 0; i < 12; i++) 170,
];

List<double> stillStanding(int frames, math.Random rng) => [
  for (var i = 0; i < frames; i++) 170 + (rng.nextDouble() - 0.5) * 6,
];

List<double> lead() => [for (var i = 0; i < 20; i++) 170];

List<double> sequence(List<List<double>> parts) => [for (final p in parts) ...p];

/// One picture of a person seen from the side, as the joints' [x, y, visibility].
Map<String, List<double>> body({
  required double knee,
  required double back,
  required double toeX,
  required bool facingLeft,
  required math.Random rng,
}) {
  const thigh = 0.25, trunk = 0.3;
  double n() => (rng.nextDouble() - 0.5) * 0.008;
  final radians = knee * math.pi / 180;
  final lean = back * math.pi / 180;
  final ankle = (x: 0.5, y: 0.9);
  final kneeAt = (x: 0.5, y: 0.7);
  final hip = (x: kneeAt.x - thigh * math.sin(radians), y: kneeAt.y + thigh * math.cos(radians));
  final shoulder = (x: hip.x + trunk * math.sin(lean), y: hip.y - trunk * math.cos(lean));
  List<double> point(({double x, double y}) p) => [
    double.parse(((facingLeft ? 1 - p.x : p.x) + n()).toStringAsFixed(4)),
    double.parse((p.y + n()).toStringAsFixed(4)),
    0.97,
  ];
  return {
    'shoulder': point(shoulder),
    'hip': point(hip),
    'knee': point(kneeAt),
    'ankle': point(ankle),
    'toe': point((x: toeX, y: 0.9)),
  };
}

void write(
  String name,
  String description, {
  required List<double> knees,
  required int correct,
  required int incorrect,
  double back = 30,
  double toeX = 0.58,
  bool facingLeft = false,
}) {
  final rng = math.Random(name.codeUnits.fold<int>(0, (a, c) => a * 31 + c) & 0xffff);
  final clip = {
    'name': name,
    'description': description,
    'source': 'synthetic',
    'fps': fps,
    'expected': {'correct': correct, 'incorrect': incorrect},
    'frames': [
      for (final k in knees)
        body(
          knee: k,
          // A person stands ready with a modest lean and leans into the squat.
          back: k >= 168 ? 30 : back,
          toeX: facingLeft ? 1 - toeX : toeX,
          facingLeft: facingLeft,
          rng: rng,
        ),
    ],
  };
  final file = File('test/fixtures/squat_clips/$name.json');
  file.writeAsStringSync('${const JsonEncoder().convert(clip)}\n');
  stdout.writeln('${file.path}: ${knees.length} frames');
}

void main() {
  final rng = math.Random(1);
  write(
    'good_three',
    'Three squats to full depth with good form.',
    knees: sequence([lead(), squat(), squat(), squat()]),
    correct: 3,
    incorrect: 0,
  );
  write(
    'good_two_facing_left',
    'Two good squats, the person faces left instead of right.',
    knees: sequence([lead(), squat(), squat()]),
    correct: 2,
    incorrect: 0,
    facingLeft: true,
  );
  write(
    'shallow_two',
    'Two dips that never get low enough.',
    knees: sequence([lead(), squat(low: 125), squat(low: 125)]),
    correct: 0,
    incorrect: 2,
  );
  write(
    'mixed_three',
    'A good squat, a shallow one, a good one.',
    knees: sequence([lead(), squat(), squat(low: 125), squat()]),
    correct: 2,
    incorrect: 1,
  );
  write(
    'bad_form_one',
    'One squat leaning far forward with the knee well in front of the toes.',
    knees: sequence([lead(), squat()]),
    correct: 0,
    incorrect: 1,
    back: 55,
    toeX: 0.4,
  );
  write(
    'standing_still',
    'Ten seconds of standing, with the jitter of a real detector. No reps.',
    knees: stillStanding(300, rng),
    correct: 0,
    incorrect: 0,
  );
}
