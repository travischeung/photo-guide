# Partner Photo Coach — agent guide

iOS camera app that gives live, recipe-based text coaching to the photographer. Read before working:

- `docs/PRD.md` — product behavior and agreed decisions (D01–D17). Governs.
- `docs/TRD.md` — implementation, performance targets, phase plan (§13).
- `PROGRESS.md` — phase summary, lanes, measurements, log.
- Linear project "Partner Photo Coach" (team `PHO`) — source of truth for task status.

## Working rules

- **Discuss before implementing.** Confirm direction with the user before starting a phase, lane, or anything not already agreed. Don't start work marked "waiting" in PROGRESS.md.
- **Update PROGRESS.md in the same change** as the work: phase status, dated log line. Task status goes in Linear.
- **Decisions go in the docs.** A change to scope or behavior updates the PRD/TRD and its decision log. On a version bump, first copy the current file to `docs/versions/YYYY-MM-DD-<DOC>-v<old>.md`.
- **Stay in your lane.** Parallel lanes own specific folders (see PROGRESS.md); don't edit another lane's files. Parallel lanes each work in their own git worktree.

## Orchestration

**Roles.** Agent definitions are in `.claude/agents/`.

| Role | Does | Model |
|---|---|---|
| Orchestrator (the main session) | Picks issues, writes briefs, launches agents, updates Linear, reports. Writes no app code. | Opus |
| `builder` | One issue, own worktree and branch, tests, PR | Sonnet; Opus for hard issues |
| `reviewer` | Reads the diff against PRD, TRD and issue. Changes nothing. | Opus |
| `researcher` | One question, written up in `docs/research/` | Sonnet |
| User | Priorities, on-device checks, merging | |

**Autonomy.** The orchestrator proposes a batch of issues and waits for the user's "go". The go covers building, committing, pushing branches and opening PRs for those issues only. It never covers merging, or the next batch.

**Where.** Builders and reviewers run in local sessions on the Mac (iOS builds need Xcode). Cloud agents are for research and docs.

**Limits.** At most 2 builders at once, never on the same files. Each stays within its lane in PROGRESS.md. A batch holds only issues that don't depend on each other. `PROGRESS.md` is the one shared file: each builder adds only its own lines, and whoever merges second resolves the conflict.

**The loop, per issue** (Linear status in bold):

1. **Todo** — ready only when it has a goal, the files it may touch, a "done when", and whether it needs the iPhone.
2. **In Progress** — one builder takes it.
3. **In Review** — tests pass, the reviewer's findings are fixed or listed in the PR, PR is open.
4. **Done** — the user merges. If CodeRabbit was requested, its findings are fixed or answered first. Issues needing the iPhone also wait for the user's device check.

**CodeRabbit.** Request it only for major business logic: coach rules and state machine, recipe evaluation and validation, coordinate transforms, capture and save (a photo could be lost), camera concurrency. Not for docs, docstrings, config, boilerplate or simple logic. It allows one review per hour.

**Brief** (what the orchestrator gives an agent): issue ID and goal, files it may touch, done-when, PRD/TRD sections to read, needs-device flag.

**Stop and ask** before changing product behavior, adding a dependency, or going beyond the issue.

**Report** (how every agent ends): what changed; how it was verified; what is unverified or left undone.

## Git: every change goes through a PR

- **Never commit or push to `main` directly.** `main` changes only by merging a PR.
- Branch from up-to-date `main`: `<type>/<short-description>`, e.g. `feat/touch-down-shutter`, `docs/trd-v0.4`, `fix/sideways-preview`.
- **Commit and PR titles follow Conventional Commits:** `<type>(<scope>): <description>`.
  - Types: `feat` (new behavior), `fix` (bug fix), `chore` (tooling, config, housekeeping), `docs`, `refactor`, `test`, `perf`.
  - Scope: the task ID when one exists (e.g. `#12`), otherwise a short task title in kebab-case (e.g. `camera`, `recipe-schema`).
  - Description: imperative, lowercase, no trailing period, ≤ 72 chars total. Examples: `feat(#12): capture on shutter touch-down`, `fix(camera): keep preview upright on resume`, `docs(trd): record lane B ordering`.
  - The PR title becomes the squash-merge commit on `main`, so it must follow this format too.
- One logical change per PR, kept small. Include the matching PROGRESS.md/doc updates in the same PR.
- PR description: what and why, how it was verified (tests run, or "needs on-device check"), and anything left undone.
- The user reviews and merges (squash). Don't merge your own PR. Delete the branch after merge.

## Product constraints that must not drift

- No overlays, silhouettes, or ghost images in the viewfinder (D03). Coaching is text, plus a light haptic when the shot is ready (D12).
- One active instruction at a time; every instruction is a physical action (F03).
- The shutter is never blocked by coaching (F06). Coaching degrades before camera responsiveness does.
- Live coaching is on-device Vision + deterministic recipe rules; no AI models, no uploads (D15, §9 privacy).
- Preview is letterboxed 4:3 so it matches the captured photo; judge composition in photo coordinates.
- "Unknown" is never treated as "fail" (TRD §7). Missing landmarks ≠ cropping.

## Code

- `ios/PhotoCoach.xcodeproj` — plain Xcode project, synchronized folders (new files in `ios/PhotoCoach/` or `ios/PhotoCoachTests/` are picked up automatically). No third-party dependencies, no XcodeGen/Tuist.
- Swift 6 strict concurrency, SwiftUI, iOS 18.0 minimum, iPhone portrait only. Tests use Swift Testing.
- `CameraService` is an actor whose executor is the session queue; UI state lives in `@MainActor @Observable CameraModel`.
- Build/test on the simulator (it has no camera — camera behavior needs a physical iPhone, done by the user):

```sh
cd ios && xcodebuild test -project PhotoCoach.xcodeproj -scheme PhotoCoach \
  -destination 'platform=iOS Simulator,name=iPhone 16,OS=18.6'
```

Pin `OS=18.6`: there are two "iPhone 16" simulators, and 18.6 keeps tests on iOS 18. It doesn't prove the 18.0 minimum; test on an 18.0 runtime when one is installed.
