# Current status — WIP (2026-12-07)

> **Experimental port. Not a finished release. Full-game compatibility is not established.**

## Reported working on the target

- ARM64 / DRM / GLES build launches and reaches gameplay.
- Text, background music, and **voice playback** are reported working.
- Start/Select mapping fix is reported working on the target input device.
- Movie skip workaround lets the game continue past movie sequences, but does not display the movies.
- OpenMP vertex processing, vertex caching, and later renderer optimizations have improved the tested scene.
- Current school-area measurement is approximately 20.5 FPS at render scale 0.75 with shadows disabled.

These are user-reported observations for one device/build, not independent certification.

## Known limitations / incomplete coverage

- **Graphical glitches:** observed, but the exact scenes, appearance, and trigger conditions have not yet been documented. This is the immediate investigation priority.
- **Movies:** black output; skipped by workaround. Movie playback remains unresolved.
- **Battles, Tartarus, town areas:** not fully tested.
- **Saving/loading:** in-game save/load is not fully tested.
- **Full playthrough:** not completed; do not claim the game is fully playable.
- **Driver comparisons:** only libmali is currently in use. Panfrost/Mesa performance is unknown and should not be manually swapped if dArkOS does not provide a safe built-in option.
- **Framebuffer cache:** the safety-adjusted DRM/GBM cache source described in earlier notes must not be assumed validated unless the user confirms the exact build and device test.

## Test matrix

| Area | Current evidence | Status |
|---|---|---|
| ARM64 / DRM / GLES launch | Reported working | Observed |
| Text | Reported working | Observed |
| Background music | Reported working | Observed |
| Voice playback | Reported working in current setup | Observed |
| Start / Select | Mapping fix reported working | Observed |
| Movie playback | Black output; sequences skipped | Unresolved |
| School-area performance | ~20.5 FPS at scale 0.75, shadows off | Preliminary, scene-specific |
| Graphical correctness | Glitches reported; details pending | Investigation needed |
| Battles | Not fully tested | Incomplete |
| Tartarus / town | Not fully tested | Incomplete |
| In-game saving/loading | Not fully tested | Incomplete |
| Full playthrough | Not completed | Untested |
| New patches | Require user build and handheld test | Untested until reported |

## Current launcher settings

See the root README for the current reported environment. Diagnostic logging should be disabled for ordinary play; use it while collecting measurements or glitch logs.
