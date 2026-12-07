# Roadmap — graphics correctness first

All future changes are proposals until applied, built, and tested on the handheld.

## Priority 1: isolate the graphical glitches

Before optimizing further, record for each glitch:

1. Exact scene/location.
2. Appearance: flicker, missing geometry, wrong colors, stretched/exploded models, black boxes, or another symptom.
3. Whether constant or triggered only after an action (camera movement, menu, transition, attack, etc.).
4. Whether it affects characters, environment, UI, shadows, or effects.
5. Last 40 lines of the device log at the glitch spot.

Then bisect one launcher switch at a time, using the same scene and camera position. Do not change several variables together. Follow [GRAPHICS_GLITCH_TRIAGE.md](GRAPHICS_GLITCH_TRIAGE.md).

If a switch removes the glitch, the goal is to fix the corresponding optimization so its performance benefit can be retained—not permanently disable it without investigation.

## Priority 2: validate broad game coverage

- Test battles, Tartarus, town areas, and scene transitions.
- Test in-game save/load.
- Record crashes, audio state, controls, and visual correctness.
- Do not claim full playability until substantial progression is tested.

## Priority 3: performance work after glitches

Potential future work, none started:

- Measure one-off frame-time spikes and upload/deletion counts before attempting shader/program-binary caching. Startup warm-up will not raise steady-state FPS.
- Investigate merging draws that share texture/state; potential benefit is speculative and risk is higher.
- Investigate GPU skinning only if profiling supports it; benefit is uncertain.
- Compare libmali and Panfrost only through a built-in reversible dArkOS option, if one exists. Do not manually replace drivers.

## Test discipline

One change per test. Same scene, same settings except the variable under test. Mark every new patch **UNTESTED** until the user reports both build and on-device results. Never rerun `build_r36s.sh` on the current patched tree.
