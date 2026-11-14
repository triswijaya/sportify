import 'package:flutter_test/flutter_test.dart';
import 'package:sportify/features/ai_trainer/data/pose.dart';

import '../../support/squat_clip.dart';

const _clips = 'test/fixtures/squat_clips';

void main() {
  final clips = loadClips(_clips);

  test('there are clips to judge the coach on', () {
    expect(clips, isNotEmpty);
    expect(clips.map((c) => c.name).toSet(), hasLength(clips.length), reason: 'clip names must be unique');
  });

  group('the coach counts what a person counted', () {
    for (final clip in clips) {
      test(clip.name, () {
        final result = evaluate(clip);
        expect(
          [result.correct, result.incorrect],
          [clip.expectedCorrect, clip.expectedIncorrect],
          reason: 'counted ok/bad vs expected ok/bad in ${clip.name}',
        );
      });
    }
  });

  test('the report lists every clip and the totals', () {
    final results = [for (final c in clips) evaluate(c)];
    // ignore: avoid_print
    print(report(results));

    expect(summarize(results).repAgreement, 1);
    expect(summarize(results).exactClips, 1);
    for (final c in clips) {
      expect(report(results), contains(c.name));
    }
  });

  group('the numbers', () {
    SquatClip clip(int ok, int bad) =>
        SquatClip(name: 'x', source: 'test', fps: 30, expectedCorrect: ok, expectedIncorrect: bad, frames: const []);

    test('a rep in the wrong group is not agreed on', () {
      final r = ClipResult(clip(2, 0), correct: 1, incorrect: 1);
      expect(r.agreed, 1);
      expect(r.exact, isFalse);
    });

    test('a rep the coach invented counts against it as much as one it missed', () {
      final missed = summarize([ClipResult(clip(4, 0), correct: 3, incorrect: 0)]);
      final invented = summarize([ClipResult(clip(3, 0), correct: 4, incorrect: 0)]);
      expect(missed.repAgreement, 0.75);
      expect(invented.repAgreement, 0.75);
    });

    test('no reps expected and none counted is a perfect clip', () {
      final s = summarize([ClipResult(clip(0, 0), correct: 0, incorrect: 0)]);
      expect(s.repAgreement, 1);
      expect(s.exactClips, 1);
    });
  });

  group('reading a clip', () {
    test('a null picture is nobody in view, and a missing visibility is full', () {
      final clip = SquatClip.fromJson({
        'name': 'n',
        'source': 'phone',
        'fps': 30,
        'expected': {'correct': 0, 'incorrect': 0},
        'frames': [
          null,
          {
            'shoulder': [0.1, 0.2],
            'hip': [0.3, 0.4, 0.5],
          },
        ],
      });

      expect(clip.frames.first, isNull);
      final pose = clip.frames.last!;
      expect(pose.shoulder!.visibility, 1);
      expect(pose.hip!.visibility, 0.5);
      expect(pose.knee, isNull);
      expect(pose, isA<Pose>());
    });

    test('a clip with no expected counts is refused', () {
      expect(() => SquatClip.fromJson({'name': 'n', 'source': 's', 'fps': 30, 'frames': []}), throwsA(anything));
    });
  });
}
