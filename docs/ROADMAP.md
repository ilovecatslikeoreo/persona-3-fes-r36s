# Roadmap — graphical correctness first

Last updated: 2026-12-07.

## Current priority: characterize graphical glitches

Before changing code, collect three details for each glitch:
1. **Where:** exact scene/location and camera view.
2. **What:** flicker, missing geometry, wrong colors, stretched/exploded models, black boxes, lighting/shadow issue, or another symptom.
3. **When:** constant, intermittent, or only after a specific action (camera movement, transition, animation, menu, battle, etc.).

At the same glitch location, capture the last 40 log lines over SSH:

```sh
tail -n 40 /roms/ports/p3fes/log.txt
```

## One-variable-at-a-time bisect

Keep the same scene and camera. Change one launcher variable, test, then restore baseline before the next test:

1. `P3_COMPACT=0` — newest change; first suspect for holes/missing model pieces.
2. `P3_ONE_PASS=0` — alpha-test / transparency differences.
3. `P3FES_SHADOWS=1` — shadow-related appearance.
4. `P3_CACHE_LAYERS=0`, then separately `P3_FAST_VERTEX=0` — layer reuse / lighting / skinning.
5. `P3_RENDER_SCALE=1.0` — off-screen scaling and upscale path.
6. `P3_FASTDRAW=0`, then separately `P3_UCACHE=0` — draw-state and uniform-cache paths.

If one switch removes the glitch, report the exact result. The goal is to repair the responsible optimization while preserving its performance benefit, not permanently disable every optimization.

## Performance work (after glitches are isolated)

- Keep the school test spot as the reference scene and compare like-for-like.
- Model-piece draws remain a notable CPU-side cost (~21,700 pieces / 5 s at ~66 µs each in the supplied notes).
- Consider draw merging only after correctness is stable; estimated benefit and risk are speculative.
- GPU skinning is a higher-risk, uncertain experiment.
- Shader warm-up or program-binary caching may reduce one-off hitches, but should not be expected to raise steady-state FPS. Measure frame-time spikes and shader/upload activity first.
- Panfrost versus libmali performance is unknown. Only test a built-in OS/driver switch if available; do not manually replace system graphics drivers on a working handheld.

## Build and test workflow

- Work in the existing WSL/chroot tree.
- **Never rerun `build_r36s.sh` on the existing working tree**; it may reset source and erase later changes.
- Make one patch at a time, preserve a `.before-NAME` backup, build `ps2_runtime` in the chroot, and only then deploy the user's own runtime.
- Mark every source change **UNTESTED** until the user reports its on-device result.
