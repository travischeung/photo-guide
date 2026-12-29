# Handoff: build the MVP in one pass

Written 2026-12-27 against `main` at `b113ecd`. You are building the whole MVP of Partner Photo Coach in one run. The user will then test it on an iPhone and we iterate from what they find.

## Goal

**North star:** help a photographer take photos their partner likes, through calm, one-step-at-a-time live coaching.

**MVP (PRD D17):** the user and their partner use it on their own iPhone. Roughly TRD §13 phases 2–5 in code, on top of the existing camera.

## Read first

1. `docs/PRD.md`: behavior. It governs.
2. `docs/TRD.md`: architecture. §4–§8 are the spec for this build.
3. `CLAUDE.md`: constraints, code and git rules.

## This run overrides the process rules

For this one-shot only:

- Skip the phase gates, timeboxes and "waiting on Phase 1" lane holds in `PROGRESS.md` and TRD §13.
- Skip the batch approval, roles and 2-builder limit in CLAUDE.md "Orchestration". Work however you like.
- One branch (`feat/mvp`) and one PR instead of small PRs. Commit in logical steps.

Everything else still applies: the product constraints, no third-party dependencies, never push to `main`, never merge.

Do not stop to ask. When something is undecided, pick the simplest option and record it under "Assumptions" in the PR.

## What exists

| Piece | State |
|---|---|
| Camera: preview (letterboxed 4:3), tap-to-focus, shutter, review/save/retry, permission and interruption handling | Written; **never verified on device** |
| Metrics logging, including launch and warm-start timing | Written; no values recorded |
| Video data output | Attached, only counts frames. Vision analysis plugs in here |
| Tests | 2 (smoke, warm-start clock) |
| Recipe, Vision, motion, coaching | **Nothing** |

Code is in `ios/PhotoCoach/` (6 Swift files). Read it before adding to it.

## Build

In this order, so a partial run still leaves something usable:

1. **Coordinate transforms** (TRD §6): Vision coordinates to photo composition. Unit tests.
2. **Analysis pipeline** (§5): about 5 Hz, one in flight, stale results dropped. Vision body pose and/or person rectangle; pick one and say why.
3. **Recipe** (§7): one bundled JSON recipe, full-body outfit, validated at load.
4. **Evaluator and coach state machine** (§7, §8): pass/fail/unknown, one instruction, dwell, hysteresis, cooldown, expiry. Pure logic with unit tests on synthetic input.
5. **UI** (PRD F03, F06–F09): one text instruction, skip and pause, haptic when ready. Shutter never blocked. VoiceOver.
6. **Checks** (PRD §6): subject size, horizontal placement and phone roll first; foot margin only if the others work.
7. **Debug overlay** (DEBUG only): raw observations, check results, state. The user needs this to tune on device. Keep it off the release build, where no overlays are allowed (D03).

**Out:** accounts, payments, AI or cloud anything, posing coaching, more recipes, voice, zoom, lens switching.

## Recipe numbers are placeholders

The recipe content was meant to come from the user's reference photos, and it has not been done. Write plausible ranges, mark them `"provenance": "placeholder"` in the JSON, and keep every threshold in that file so tuning needs no code change.

## Done when

- `feat/mvp` builds under Swift 6 and the simulator tests pass (command in CLAUDE.md).
- The app launches in the simulator. It has no camera there: never claim camera, Vision-on-live-video, haptic or performance behavior works.
- `PROGRESS.md` says what was built and what is unverified.
- The PR is open with: assumptions, unverified list, and an ordered iPhone test script.
- CodeRabbit requested on the PR (`@coderabbitai review`); it is a required check on `main`.

## Verify on device (user, afterwards)

- Left/right and up/down instructions point the correct way, on an asymmetric scene. This is the likeliest bug.
- Roll sign against a level.
- The camera checks in `docs/plans/wave-1/02-device-session.md`.
- Guidance does not flicker or reverse near a threshold.
- Preview stays smooth and the phone stays cool for 10 minutes.

## Where the project records live

- Linear: project "Partner Photo Coach", team `PHO`. Leave statuses alone; the orchestrator updates them after review.
- Open decisions for the user: PHO-2 (Phase 1 scope), PHO-27 (shutter on touch-down), PHO-29 (24 MP). Do not decide them; keep current behavior.
