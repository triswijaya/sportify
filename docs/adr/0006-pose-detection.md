# ADR 0006: Squat coach on ML Kit pose detection

## Status
Accepted

## Context
The app counts squats and says what to fix, using the phone's camera. The detection has to run on the device: a
person exercising in front of a camera should not have their picture leave the phone, and a round trip to a server
would be too slow to coach a movement that takes a second or two.

One move first (the squat), seen from the side, so the first version has to be right about one thing before it
learns more.

## Decision
- **Detector.** Google ML Kit pose detection (`google_mlkit_pose_detection`) with the `camera` package feeding it. It
  runs on the device and reports 33 body points, the same set MediaPipe uses.
- **Behind our own interface.** The coach only knows `PoseDetector` (a stream of poses, a preview, start and stop).
  If ML Kit's frame rate or accuracy is not enough on a mid-range phone, MediaPipe can replace it through a platform
  channel without touching the coach or the screen.
- **The coach is plain Dart.** `SquatCoach` takes a pose and returns a frame: the phase of the squat, what to say,
  and the count. It has no camera, clock or Flutter in it, so an invented or recorded sequence of poses gives the
  same answer every time and the logic is tested without a phone.
- **Only the side facing the camera.** The detector reports both sides; the adapter keeps the side it is surer of
  (shoulder, hip, knee, ankle, toe). A squat seen from the side needs nothing else.
- **Anti-jitter.** Angles are smoothed, and a rep needs the whole path (stand, go down, hold the bottom, rise, stand
  again), each for a few pictures. A wobble of the knee or a detector that loses the person for a moment is not a
  rep, and losing the person starts the wait again.
- **Form rules.** Back lean between 20 and 45 degrees, knee not lower than 50 degrees, not shallower than 80 on the
  way down, and the knee not past the toe. One small mistake does not spoil a rep, two do. The thresholds and the
  state machine are ported from the web version, where they were settled by trying real squats.

## Consequences
- The logic is covered by tests on invented bodies built from angles: good and shallow reps, standing still with
  noise, losing the person, low confidence, each mistake, facing either way.
- **Not measured yet.** Accuracy against labelled clips of real squats, and frames per second on a mid-range phone,
  have not been measured. On an Android emulator the whole path runs (camera, model, coach), but the emulator's
  camera shows no person, so only "step into the frame" was seen there. On iOS the screen was checked with a scripted
  body, because the simulator has no camera. Both numbers are needed before this is called accurate.
- ML Kit adds the model to the app and, on iOS, a Swift package; the iOS simulator build was checked and works.
- Android and iOS ask for the camera the first time the coach opens. A refusal shows a message and a retry, not a
  blank screen.
