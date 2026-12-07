# Current status — ACTIVE WIP

> **Not a finished port.** This is a user-reported snapshot for one R36S clone and one software/driver setup, not a compatibility certification.

Last updated: 2026-12-07.

## Observed working (user-reported)

- Builds and launches on the target aarch64 / DRM / GLES setup.
- Reaches playable 3D scenes.
- Text rendering and background music work.
- **Voice playback works in the current setup.**
- Start/Select input mapping fix is applied and reported working.
- Movie skipping workaround allows progression past movie sequences.
- Several CPU-side graphics optimizations have improved the measured school scene.

## Known issues / incomplete coverage

- **Graphical glitches:** present but not yet characterized. First collect the scene, visual symptom, timing/trigger, and log tail before changing settings.
- **Movies:** black output on the tested setup; movies are skipped. Actual movie playback is unresolved.
- **Battles, Tartarus, town areas, save/load, and full-game progression:** not systematically tested.
- **Performance:** scene-dependent. The school test spot is around 20.5 FPS under the current reported settings; do not generalize this to all areas.
- **Streaming experiment:** no gain; keep `P3_STREAM=0`.
- **DRM framebuffer-cache safety patch:** older archived script/source change is not confirmed as the current tested device state. Do not mark it validated without a fresh build and handheld test.

## Feature/test matrix

| Area | Current evidence | Status |
|---|---|---|
| Target build and launch | User reports working | Observed |
| 3D gameplay scenes | User reports playable scenes | Partial |
| Text | Working | Observed |
| Background music | Working | Observed |
| Voice playback | Now working in current setup | Observed |
| Movies | Black output; skipped by workaround | Unresolved |
| Start / Select | Mapping fix reported working | Observed |
| School scene performance | ~20.5 FPS at scale 0.75, shadows off | Single-scene measurement |
| Battles | Not systematically tested | Untested |
| Tartarus / town | Not systematically tested | Untested |
| Save / load | Not systematically tested | Untested |
| Full playthrough | Not completed / not established | Untested |

## Test discipline

A patch is **TESTED** only after the user reports the build result and on-device behavior. Build success alone is not a device test. Keep observations tied to the exact scene and launcher settings.
