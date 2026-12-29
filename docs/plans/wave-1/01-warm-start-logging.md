# 01 — Warm-start timing (PHO-28)

**Owner:** builder. **Needs iPhone:** no to build, yes to confirm.

## Goal
Each time the app returns from the background, log once how long until the first new camera frame:
`startup: warm → first frame N ms`, in the `metrics` log category.

## Files you may touch
`ios/PhotoCoach/CameraService.swift`, `ios/PhotoCoach/Metrics.swift`, `ios/PhotoCoachTests/`, `PROGRESS.md`.

## Notes
- The launch timing is in `FrameCounter` (`CameraService.swift`). Its state is touched only on the frames queue; keep it that way under Swift 6.
- Start the clock when the app is about to enter the foreground. Control Center or an incoming-call banner without backgrounding must not log.
- A frame delivered before backgrounding must not count as the first new frame.
- Do not restructure the camera code or add UI.

## Done when
- The line is logged once per return from background, and never on cold launch.
- Simulator tests pass, with a small test for the arm-once logic.
- `PROGRESS.md`: open item about warm-start updated, dated log line added.
- PR `feat(#PHO-28): log warm-start time to first frame` is open. No CodeRabbit (simple logic). Not merged.

## Unverified until plan 02
The simulator has no camera, so the number itself needs the iPhone.

## Proposed changes
