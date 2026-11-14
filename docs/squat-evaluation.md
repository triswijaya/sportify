# Squat coach evaluation

How the squat coach is measured against clips, what the clips in the repository are, and what is still unmeasured.

## The idea

The coach (`SquatCoach`) is pure logic: it takes one pose per camera picture and counts reps. So a recorded sequence of
poses gives the same answer every time, and it can be judged against what a person counted when they watched the same
set. A clip is that sequence plus the person's count.

## A clip

One JSON file in `app/test/fixtures/squat_clips/`:

```json
{
  "name": "good_three",
  "source": "synthetic",
  "fps": 30,
  "expected": { "correct": 3, "incorrect": 0 },
  "frames": [
    null,
    { "shoulder": [0.62, 0.41, 0.97], "hip": [0.51, 0.55, 0.96], "knee": [0.5, 0.7, 0.98],
      "ankle": [0.5, 0.9, 0.99], "toe": [0.58, 0.9, 0.9] }
  ]
}
```

- `frames` has one entry per picture. `null` means nobody was in view. A joint is `[x, y, visibility]`, with x and y from
  0 to 1 across and down the picture, the same numbers the pose detector reports. Visibility may be left out (it then
  counts as 1).
- `expected` is what a person counted: `correct` reps (full depth, no more than one form mistake) and `incorrect` ones
  (too shallow, or two or more mistakes). The labeller counts by the coach's rules, written in `squat_coach.dart`.
- `source` is `synthetic` or what recorded it (for example the phone model).

## Running it

```bash
cd app
flutter test test/features/ai_trainer/squat_clips_test.dart
```

The test fails when any clip is counted differently from its label, and prints a table:

```
clip                      source     expected (ok/bad)  counted (ok/bad)  exact
mixed_three               synthetic  2/1                2/1               yes
reps in the right group: 100.0%   clips counted exactly: 100.0%
```

Two numbers summarise a set of clips:

- **Reps in the right group**: reps the coach put in the same group (correct or incorrect) as the person, divided by
  the larger of the reps expected and the reps counted. A rep the coach invented hurts as much as one it missed.
- **Clips counted exactly**: the share of clips where both counts match.

## The clips in the repository

All six are **synthetic**: a stick figure with scripted joint angles and a little detector noise, made by
`app/tool/make_sample_squat_clips.dart` (`dart run tool/make_sample_squat_clips.dart` from `app/`). They cover good
squats, a person facing left, shallow dips, a mixed set, bad form and standing still.

They prove the evaluation works and pin the coach's behaviour on known movements, so a change to a threshold that breaks
one shows up. They do **not** say how accurate the coach is on real people. A score of 100% on invented clips is
expected, since the clips were built from the same ideas as the rules.

## What is still unmeasured

- **Accuracy on real people.** It needs clips of real squats, recorded on a phone, side on, with a person's count for
  each. Different bodies, clothes, lighting and camera angles are where a detector and the thresholds will disagree. Add
  such a clip as a new file with `source` set to the phone, and the same test judges it.
- **Frames per second on a phone.** The clips are read without a clock. How many pictures per second the detector
  delivers on a mid-range phone is measured on the device, not here.
- **A way to record clips.** The app does not yet save the poses it sees. Until it does, a real clip has to be exported
  from the detector's output by a throwaway script.
