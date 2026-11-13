import 'dart:math' as math;

import 'pose.dart';

/// The angle in degrees, 0 to 180, at [b] between the lines to [a] and to [c].
double angleBetween(Landmark a, Landmark b, Landmark c) {
  final bax = a.x - b.x;
  final bay = a.y - b.y;
  final bcx = c.x - b.x;
  final bcy = c.y - b.y;
  final lengths = math.sqrt(bax * bax + bay * bay) * math.sqrt(bcx * bcx + bcy * bcy);
  if (lengths == 0) return 0;
  final cosine = ((bax * bcx + bay * bcy) / lengths).clamp(-1.0, 1.0);
  return math.acos(cosine) * 180 / math.pi;
}

/// How far the line from [a] to [b] leans from straight up and down: 0 is vertical, 90 is flat.
double angleFromVertical(Landmark a, Landmark b) => math.atan2((b.x - a.x).abs(), (b.y - a.y).abs()) * 180 / math.pi;

/// Where a squat is. Waiting is "not standing ready yet"; standing is the moment after a rep.
enum SquatPhase { waiting, ready, descend, bottom, ascend, standing }

/// How the coach feels about the last moment.
enum Severity { neutral, good, warn, bad }

/// What can go wrong in a squat. Lowering the hips is only a cue while going down, so it does not count against
/// a rep; the others do.
enum SquatMistake {
  tooUpright('Too upright', counts: true),
  forwardLean('Too much forward lean', counts: true),
  tooDeep('Squat too deep', counts: true),
  kneeOverToe('Knee over toe', counts: true),
  lowerHips('Lower your hips', counts: false);

  const SquatMistake(this.label, {required this.counts});

  final String label;
  final bool counts;
}

/// The numbers the coach works from. The thresholds are what v1 settled on by trying real squats.
class SquatConfig {
  const SquatConfig();

  /// Below this a point is not trusted, and the coach waits.
  final double minVisibility = 0.60;

  /// Standing "ready": legs nearly straight and not leaning much, held for [readyHoldFrames].
  final double readyKneeMin = 155;
  final double readyBackMax = 35;
  final int readyHoldFrames = 10;

  /// Going down starts after the knee has closed this much from where it stood, for [framesToDescend] frames.
  final double descentTriggerDrop = 8;
  final int framesToDescend = 3;
  final double movementMinDelta = 1.2;

  /// The bottom is a knee at or below this for [bottomHoldFrames] frames; rising starts [ascendTriggerRise] above it.
  final double bottomKneeMax = 105;
  final int bottomHoldFrames = 2;
  final double ascendTriggerRise = 6;

  /// Back standing: knee at or above this for [framesToStand] frames.
  final double standingKneeMin = 150;
  final int framesToStand = 4;

  /// Form: the back leans between these (degrees from vertical), the knee goes no lower than [kneeDeep] and
  /// should pass [kneeShallow] on the way down.
  final double backMin = 20;
  final double backMax = 45;
  final double kneeShallow = 80;
  final double kneeDeep = 50;

  /// The knee may pass the toe by this much of the picture's width before it counts as over the toe.
  final double kneeOverToeMargin = 0.03;

  /// How much of each new reading goes into the smoothed angle (the rest is the old value).
  final double smoothing = 0.25;
}

/// A finished rep.
class SquatRep {
  const SquatRep({required this.correct, required this.mistakes, required this.reachedDepth});

  final bool correct;
  final List<String> mistakes;
  final bool reachedDepth;
}

/// What the coach says about one picture.
class SquatFrame {
  const SquatFrame({
    required this.phase,
    required this.feedback,
    required this.severity,
    required this.correctReps,
    required this.incorrectReps,
    this.kneeAngle,
    this.backAngle,
    this.rep,
  });

  final SquatPhase phase;
  final String feedback;
  final Severity severity;
  final int correctReps;
  final int incorrectReps;

  /// The smoothed angles, null while nobody is in view.
  final double? kneeAngle;
  final double? backAngle;

  /// Set only on the picture where a rep was completed.
  final SquatRep? rep;

  int get totalReps => correctReps + incorrectReps;
}

/// Counts squats from a stream of poses seen from the side, and says what to fix. Pure logic with no camera and no
/// clock in it, so a recorded or invented sequence gives the same answer every time.
///
/// Ported from the v1 trainer: smoothing keeps the jitter of the detector out, and a state machine that has to see
/// a whole stand, descent, bottom and rise (each for a few pictures) keeps a wobble from counting as a rep.
class SquatCoach {
  SquatCoach({this.config = const SquatConfig()});

  final SquatConfig config;

  SquatPhase _phase = SquatPhase.waiting;
  double? _knee;
  double? _back;
  double? _previousKnee;
  double? _readyBaseline;
  double? _bottomBaseline;
  int _readyFrames = 0;
  int _descentFrames = 0;
  int _standingFrames = 0;
  int _bottomFrames = 0;
  bool _reachedBottom = false;
  final _repMistakes = <SquatMistake>{};
  List<SquatMistake> _frameMistakes = const [];
  int _correct = 0;
  int _incorrect = 0;

  SquatPhase get phase => _phase;

  void reset() {
    _phase = SquatPhase.waiting;
    _knee = _back = _previousKnee = _readyBaseline = _bottomBaseline = null;
    _readyFrames = _descentFrames = _standingFrames = _bottomFrames = 0;
    _reachedBottom = false;
    _repMistakes.clear();
    _frameMistakes = const [];
    _correct = _incorrect = 0;
  }

  /// Takes the next picture's pose (null when nobody is in view) and returns what the coach makes of it.
  SquatFrame update(Pose? pose) {
    final c = config;
    if (pose == null || !_trusted(pose)) {
      _restart();
      return _frame(null, 'Step into the frame, side on', Severity.neutral);
    }

    final shoulder = pose.shoulder!, hip = pose.hip!, knee = pose.knee!, ankle = pose.ankle!;
    _knee = _smooth(_knee, angleBetween(hip, knee, ankle));
    _back = _smooth(_back, angleFromVertical(shoulder, hip));
    final kneeAngle = _knee!, backAngle = _back!;

    final delta = _previousKnee == null ? 0.0 : kneeAngle - _previousKnee!;
    _previousKnee = kneeAngle;

    SquatRep? rep;
    final ready = kneeAngle >= c.readyKneeMin && backAngle < c.readyBackMax;

    switch (_phase) {
      case SquatPhase.waiting:
        if (ready) {
          if (++_readyFrames >= c.readyHoldFrames) {
            _phase = SquatPhase.ready;
            _readyBaseline = kneeAngle;
            _readyFrames = 0;
          }
        } else {
          _readyFrames = 0;
        }
      case SquatPhase.ready:
        if (!ready) {
          if (kneeAngle < c.readyKneeMin - 10) {
            final drop = (_readyBaseline ?? kneeAngle) - kneeAngle;
            if (drop >= c.descentTriggerDrop) {
              _descentFrames = delta < -c.movementMinDelta ? _descentFrames + 1 : math.max(0, _descentFrames - 1);
              if (_descentFrames >= c.framesToDescend) {
                _phase = SquatPhase.descend;
                _descentFrames = 0;
                _reachedBottom = false;
                _repMistakes.clear();
                _bottomBaseline = null;
              }
            }
          } else if (kneeAngle > (_readyBaseline ?? 0)) {
            _readyBaseline = kneeAngle;
          }
        } else if (kneeAngle > (_readyBaseline ?? 0)) {
          _readyBaseline = kneeAngle;
        }
      case SquatPhase.descend:
        _collect();
        if (kneeAngle <= c.bottomKneeMax) {
          _bottomFrames = 1;
          _bottomBaseline = kneeAngle;
          _phase = SquatPhase.bottom;
        } else if (kneeAngle >= c.standingKneeMin) {
          // Back up without ever getting low: a rep that did not count.
          if (++_standingFrames >= c.framesToStand) {
            rep = _finish(completedAscent: false);
            _phase = SquatPhase.ready;
            _standingFrames = 0;
          }
        } else {
          _standingFrames = 0;
        }
      case SquatPhase.bottom:
        _collect();
        if (kneeAngle <= c.bottomKneeMax) {
          _bottomFrames++;
          if (kneeAngle < (_bottomBaseline ?? kneeAngle)) _bottomBaseline = kneeAngle;
          if (_bottomFrames >= c.bottomHoldFrames) _reachedBottom = true;
        } else if (kneeAngle > c.bottomKneeMax + c.ascendTriggerRise) {
          _phase = SquatPhase.ascend;
        }
      case SquatPhase.ascend:
        _collect();
        if (kneeAngle >= c.standingKneeMin) {
          if (++_standingFrames >= c.framesToStand) {
            rep = _finish(completedAscent: true);
            _phase = SquatPhase.standing;
            _standingFrames = 0;
          }
        } else {
          _standingFrames = math.max(0, _standingFrames - 1);
        }
      case SquatPhase.standing:
        if (ready) {
          _phase = SquatPhase.ready;
          _readyBaseline = kneeAngle;
        } else if (kneeAngle < c.readyKneeMin - 15) {
          _phase = SquatPhase.waiting;
        }
    }

    final (feedback, severity) = _judge(pose, kneeAngle, backAngle);
    return _frame(rep, feedback, severity);
  }

  bool _trusted(Pose p) {
    final points = [p.shoulder, p.hip, p.knee, p.ankle];
    return points.every((m) => m != null && m.visibility >= config.minVisibility);
  }

  /// Losing the person starts the wait again, as if the set had not begun.
  void _restart() {
    _phase = SquatPhase.waiting;
    _readyFrames = _descentFrames = _standingFrames = 0;
    _previousKnee = null;
    _knee = _back = null;
  }

  double _smooth(double? before, double next) =>
      before == null ? next : before * (1 - config.smoothing) + next * config.smoothing;

  void _collect() {
    for (final mistake in _frameMistakes) {
      if (mistake.counts) _repMistakes.add(mistake);
    }
  }

  SquatRep _finish({required bool completedAscent}) {
    final reachedDepth = _reachedBottom;
    // One small mistake does not spoil a rep: a single jittery picture should not.
    final correct = completedAscent && reachedDepth && _repMistakes.length <= 1;
    correct ? _correct++ : _incorrect++;
    final mistakes = [for (final m in _repMistakes) m.label, if (!reachedDepth) 'Did not reach full squat depth'];
    _reachedBottom = false;
    _repMistakes.clear();
    _bottomBaseline = null;
    _bottomFrames = 0;
    return SquatRep(correct: correct, mistakes: mistakes, reachedDepth: reachedDepth);
  }

  /// The words for this picture, and the mistakes it shows (kept for the rep in progress).
  (String, Severity) _judge(Pose pose, double knee, double back) {
    final c = config;
    final mistakes = <SquatMistake>[];
    String? feedback;
    var severity = Severity.neutral;

    switch (_phase) {
      case SquatPhase.waiting:
        _frameMistakes = const [];
        return ('Stand upright to begin', Severity.neutral);
      case SquatPhase.ready || SquatPhase.standing:
        _frameMistakes = const [];
        return back > c.backMax
            ? ('Stand tall, reduce the forward lean', Severity.warn)
            : ('Ready, begin your squat', Severity.good);
      case SquatPhase.descend || SquatPhase.bottom || SquatPhase.ascend:
        break;
    }

    if (_phase != SquatPhase.ascend && knee <= 130 && back < c.backMin) {
      mistakes.add(SquatMistake.tooUpright);
      feedback = 'Lean slightly forward';
      severity = Severity.warn;
    } else if (back > c.backMax) {
      mistakes.add(SquatMistake.forwardLean);
      feedback = 'Chest up, reduce the lean';
      severity = Severity.bad;
    }
    if (_phase == SquatPhase.descend && knee > c.kneeShallow) {
      mistakes.add(SquatMistake.lowerHips);
      if (feedback == null) {
        feedback = 'Keep going, lower your hips more';
        severity = Severity.warn;
      }
    }
    if (_phase == SquatPhase.bottom && knee < c.kneeDeep) {
      mistakes.add(SquatMistake.tooDeep);
      if (feedback == null) {
        feedback = 'Too deep, come up just a little';
        severity = Severity.bad;
      }
    }
    final kneePoint = pose.knee!, anklePoint = pose.ankle!, hipPoint = pose.hip!;
    final toeX = (pose.toe ?? anklePoint).x;
    final facingRight = hipPoint.x < kneePoint.x;
    final pastToe = facingRight ? kneePoint.x > toeX + c.kneeOverToeMargin : kneePoint.x < toeX - c.kneeOverToeMargin;
    if (pastToe) {
      mistakes.add(SquatMistake.kneeOverToe);
      if (feedback == null) {
        feedback = 'Knee past the toes, sit back more';
        severity = Severity.warn;
      }
    }
    _frameMistakes = mistakes;

    if (mistakes.isEmpty) {
      return switch (_phase) {
        SquatPhase.bottom => ('Perfect depth, great squat', Severity.good),
        SquatPhase.descend => ('Good, keep descending', Severity.good),
        _ => ('Drive up, almost there', Severity.good),
      };
    }
    return (feedback ?? 'Check your form', severity);
  }

  SquatFrame _frame(SquatRep? rep, String feedback, Severity severity) => SquatFrame(
    phase: _phase,
    feedback: feedback,
    severity: severity,
    correctReps: _correct,
    incorrectReps: _incorrect,
    kneeAngle: _knee,
    backAngle: _back,
    rep: rep,
  );
}
