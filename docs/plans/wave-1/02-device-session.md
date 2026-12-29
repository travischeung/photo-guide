# 02 — iPhone session (PHO-3 to PHO-10)

**Owner:** user. **Before:** plan 01 merged, latest `main` pulled.
Open `ios/PhotoCoach.xcodeproj`, run on the iPhone (the free signing expires after 7 days).
Read timings in Xcode's console or Console.app, filter `metrics`.

| Step | Check | Pass when | Issue | Result |
|---|---|---|---|---|
| a | Preview and tap-to-focus | Upright, smooth; focus square and focus change | PHO-3 | |
| b | First Save, choose **Don't Allow** | Settings path is offered, photo still there | PHO-5 | |
| c | Allow Photos; capture, save, retake | Saved portrait photo in Photos; retake discards; note resolution | PHO-4, PHO-5 | |
| d | Control Center, a call, background and return | "Camera paused" where expected, then resumes | PHO-7 | |
| e | 5–10 each: cold launch, warm return, shots | Table in `PROGRESS.md` filled, iPhone model noted | PHO-9 | |
| f | Same scene in Apple's Camera | Notes on shutter feel, smoothness, resolution, sharpness, color | PHO-10 | |
| g | Turn camera access off | Explanation screen with Open Settings | PHO-6 | |
| h | Run 10 minutes | About 30 fps, drops near 0, phone not hot | PHO-8 | |

Exclude the very first launch from timings (the permission prompt inflates it).
Discard any run where you left the app before the camera appeared, or returned while a call still held the camera: those numbers include the wait.
The cold-launch number starts when app code starts, so it is shorter than what you feel.
A full-storage save failure is optional: only if easy to reproduce.

## Proposed changes
