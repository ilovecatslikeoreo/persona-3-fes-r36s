# Renderer experiments and patch history

> Outcomes are from the user's reports and apply to the tested scene/device only. A patch being present in the repository does not mean it is currently enabled or universally correct.

## Reported retained / active changes

| Experiment | Change / control | Reported result or current status |
|---|---|---|
| ARM64 / GLES build | Device compatibility, DRM/GLES build path | Required baseline; do not rerun bootstrap casually |
| Skip movies | Movie sequences marked finished | Workaround works; movie playback itself remains broken |
| Button mapping | evdev Start/Select mapping | Reported working |
| Mesh timers | Mesh timing diagnostics | Diagnostic |
| OpenMP threads | Parallel vertex loops, Cortex-A35 tuning | Helped; 3 threads slightly better than 4 |
| Vertex cache | Reuse unchanged static vertex data; earlier control `P3_VERTEX_CACHE=0` | Major earlier gain; broad visual testing still needed |
| Page flip v2 | DRM page-flip presentation path | Included in latest script archive; current validation depends on user's working tree |
| Render scale / upscale | Off-screen render and scaling; `P3_RENDER_SCALE` | Current scale 0.75; visual artifacts possible |
| Fast2D | Dedicated streaming VBO for 2D draws | Reported 2D cost reduction from ~33 ms to ~2.6 ms |
| Models | Vertex CPU timer, math flags, optional `P3_ONE_PASS=1` | One-pass may change alpha-test/transparency behavior |
| Layers | Reuse static parts with dual/environment pass | Visual correctness needs checking |
| Fastvertex | Vectorized skinning/lighting | Visual correctness needs checking |
| DTX voice fix | Renderer created for unknown CRI DTX handles | Voice playback now reported working |
| Uniform cache (ucache) | Skip identical shader-uniform updates; `P3_UCACHE=0` disables | Current visual correctness needs checking |
| Fastdraw | Leaner DrawMesh; `P3_FASTDRAW=0` disables | Current visual correctness needs checking |
| Drawsplit | Optional draw timing diagnostics | Diagnostic |
| Stream | Ring-buffer upload; `P3_STREAM=0` disables | No gain; keep disabled |
| Compact | Each model piece retains only vertices referenced by its triangles; `P3_COMPACT=0` disables | Major vertex-count reduction; newest change and first suspect for missing geometry/holes |

## Reported failed / reverted experiments

| Experiment | Outcome |
|---|---|
| Buffer orphaning / speed test | No improvement; undone |
| HUD buffer count increase | No improvement; reverted to one buffer |
| Four OpenMP threads | Slightly worse than three |
| Stream ring-buffer upload | No gain; keep `P3_STREAM=0` |

## Visual-correctness switches

Investigate one at a time in the same scene, reverting each test before moving to the next:
1. `P3_COMPACT=0` — newest broad model-geometry change; most relevant if triangles/parts are missing.
2. `P3_ONE_PASS=0` — alpha-test / transparency path.
3. `P3FES_SHADOWS=1` — shadow appearance.
4. `P3_CACHE_LAYERS=0`, then separately `P3_FAST_VERTEX=0` — layer reuse / skinning and lighting.
5. `P3_RENDER_SCALE=1.0` — isolate scaling/upscale artifacts.
6. `P3_FASTDRAW=0`, then separately `P3_UCACHE=0` — draw state / uniform caching.

These are diagnostic toggles, not confirmed fixes. Preserve the current baseline and change only one variable per test.
