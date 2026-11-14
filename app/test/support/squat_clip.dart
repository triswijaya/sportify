import 'dart:convert';
import 'dart:io';

import 'package:sportify/features/ai_trainer/data/pose.dart';
import 'package:sportify/features/ai_trainer/data/squat_coach.dart';

/// A recorded set of squats: one pose per picture, and what a person counted when they watched it.
///
/// The file is JSON: `name`, `source` (`synthetic` or what recorded it), `fps`, `expected` with `correct` and
/// `incorrect`, and `frames`, each either null (nobody in view) or an object with `shoulder`, `hip`, `knee`, `ankle`
/// and `toe` as `[x, y, visibility]`, x and y from 0 to 1 across and down the picture.
class SquatClip {
  const SquatClip({
    required this.name,
    required this.source,
    required this.fps,
    required this.expectedCorrect,
    required this.expectedIncorrect,
    required this.frames,
  });

  factory SquatClip.fromJson(Map<String, dynamic> json) {
    Landmark? landmark(Object? raw) {
      if (raw == null) return null;
      final v = (raw as List).cast<num>();
      return Landmark(v[0].toDouble(), v[1].toDouble(), visibility: v.length > 2 ? v[2].toDouble() : 1);
    }

    Pose? pose(Object? raw) {
      if (raw == null) return null;
      final m = raw as Map<String, dynamic>;
      return Pose(
        shoulder: landmark(m['shoulder']),
        hip: landmark(m['hip']),
        knee: landmark(m['knee']),
        ankle: landmark(m['ankle']),
        toe: landmark(m['toe']),
      );
    }

    final expected = json['expected'] as Map<String, dynamic>;
    return SquatClip(
      name: json['name'] as String,
      source: json['source'] as String,
      fps: (json['fps'] as num).toInt(),
      expectedCorrect: (expected['correct'] as num).toInt(),
      expectedIncorrect: (expected['incorrect'] as num).toInt(),
      frames: [for (final f in json['frames'] as List) pose(f)],
    );
  }

  final String name;
  final String source;
  final int fps;
  final int expectedCorrect;
  final int expectedIncorrect;
  final List<Pose?> frames;

  int get expectedTotal => expectedCorrect + expectedIncorrect;
}

/// What the coach counted for one clip, next to what a person counted.
class ClipResult {
  const ClipResult(this.clip, {required this.correct, required this.incorrect});

  final SquatClip clip;
  final int correct;
  final int incorrect;

  bool get exact => correct == clip.expectedCorrect && incorrect == clip.expectedIncorrect;

  /// Reps the coach put in the same group (correct or not) as the person did.
  int get agreed => _min(correct, clip.expectedCorrect) + _min(incorrect, clip.expectedIncorrect);

  static int _min(int a, int b) => a < b ? a : b;
}

/// Plays a clip through a fresh coach, the way the camera would, and reports its final count.
ClipResult evaluate(SquatClip clip) {
  final coach = SquatCoach();
  SquatFrame? last;
  for (final pose in clip.frames) {
    last = coach.update(pose);
  }
  return ClipResult(clip, correct: last?.correctReps ?? 0, incorrect: last?.incorrectReps ?? 0);
}

/// Every `.json` clip in [directory], in name order.
List<SquatClip> loadClips(String directory) {
  final files = Directory(directory).listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [for (final f in files) SquatClip.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>)];
}

/// The numbers for a set of results: the share of reps put in the right group, and of clips counted exactly.
({double repAgreement, double exactClips}) summarize(List<ClipResult> results) {
  final expected = results.fold<int>(0, (a, r) => a + r.clip.expectedTotal);
  final counted = results.fold<int>(0, (a, r) => a + r.correct + r.incorrect);
  final agreed = results.fold<int>(0, (a, r) => a + r.agreed);
  // Reps the coach invented count against it as much as reps it missed.
  final denominator = expected > counted ? expected : counted;
  return (
    repAgreement: denominator == 0 ? 1 : agreed / denominator,
    exactClips: results.isEmpty ? 1 : results.where((r) => r.exact).length / results.length,
  );
}

/// A table of the results, for the console.
String report(List<ClipResult> results) {
  final buffer = StringBuffer()
    ..writeln('clip                      source     expected (ok/bad)  counted (ok/bad)  exact');
  for (final r in results) {
    buffer.writeln(
      '${r.clip.name.padRight(25)} ${r.clip.source.padRight(10)} '
      '${'${r.clip.expectedCorrect}/${r.clip.expectedIncorrect}'.padRight(18)} '
      '${'${r.correct}/${r.incorrect}'.padRight(17)} ${r.exact ? 'yes' : 'NO'}',
    );
  }
  final s = summarize(results);
  buffer.writeln(
    'reps in the right group: ${(s.repAgreement * 100).toStringAsFixed(1)}%   '
    'clips counted exactly: ${(s.exactClips * 100).toStringAsFixed(1)}%',
  );
  return buffer.toString();
}
