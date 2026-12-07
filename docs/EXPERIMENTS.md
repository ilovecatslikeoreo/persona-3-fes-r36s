# Renderer and platform experiment history

> Outcomes below are the user's reported results on the target device. “Applied/retained” does not mean every game area has been validated. Keep each new test isolated and record regressions.

## Build, platform, input, and diagnostics

| Experiment/script | Purpose / recorded result | Current note |
|---|---|---|
| `build_r36s.sh` | ARM64 compatibility, GLES 3 renderer, PIC, DRM build setup; FFmpeg/LTO disabled | Bootstrap history only; **do not rerun on the current tree** |
| `movie_test.sh` | Movie presentation/decode diagnostics | Did not fix black movie output |
| `skip_movies.sh` | Marks movie sequences finished | Workaround; movies remain unsupported |
| `fix_buttons.sh` | Maps evdev 704/705 to Select/Start | Reported working |
| `mesh_timers.sh` | Mesh timing diagnostics | Diagnostic |
| `swap_timers.sh` | EGL/DRM presentation timing | Diagnostic |
| `drawsplit.sh` | Splits draw-path timing | Diagnostic |
| `dtx_diag.sh`, `dtx_diag_v2.sh` | CRI DTX/voice diagnostics and fix workflow | Voice playback now reported working; preserve both as history |
| `apply_fb_cache.sh` | DRM/GBM framebuffer cache | Experimental; do not assume safety-adjusted local source is identical or tested |

## Performance experiments

| Experiment/script | Change / result | Current note |
|---|---|---|
| `speed_test.sh` | Buffer orphaning | No gain; reverted |
| `threads.sh` | OpenMP vertex loops and Cortex-A35 tuning | Helped; 3 threads slightly better than 4 |
| `vertex_cache.sh` | Reuse unchanged, unskinned vertex data | Major reported gain; broad scene testing still needed |
| `hud_buffers.sh` | Raised raylib batch buffers to 64 | No gain; reverted |
| `page_flip.sh`, `page_flip_v2.sh` | DRM page-flip presentation experiments | Scripts retained; current active state/results must be checked against the user's tree |
| `render_scale.sh` | Adds `P3_RENDER_SCALE` control | Active setting reported as 0.75 |
| `upscale.sh` | Off-screen render/upscale path | Applied in working setup; visual correctness must be checked |
| `fast2d.sh` | Dedicated streaming VBO for 2D draws | Reported 2D cost reduction from ~33 ms to ~2.6 ms |
| `models.sh` | Vertex CPU timing, math flags, `P3_ONE_PASS` option | One-pass can change alpha-test/transparency appearance |
| `layers.sh` | Reuse static model parts across dual/environment pass | Visual differences possible; test scene-by-scene |
| `fastvertex.sh` | Vectorized skinning/lighting path | Visual differences possible; test skinning/lighting |
| `ucache.sh` | Skip identical shader-uniform updates; `P3_UCACHE=0` disables | State-sensitive; bisect if glitches |
| `fastdraw.sh` | Leaner DrawMesh path; `P3_FASTDRAW=0` disables | State-sensitive; bisect if glitches |
| `stream.sh` | Ring-buffer upload path | No gain; keep off with `P3_STREAM=0` |
| `compact.sh` | Compact each model piece to vertices referenced by its triangles; `P3_COMPACT=0` disables | Largest recent gain; first suspect for missing geometry/holes |

## Current visual-risk switches

These can change rendered output and should be isolated one at a time:

- `P3_COMPACT=0`
- `P3_ONE_PASS=0`
- `P3FES_SHADOWS=1`
- `P3_CACHE_LAYERS=0`
- `P3_FAST_VERTEX=0`
- `P3_RENDER_SCALE=1.0`
- `P3_FASTDRAW=0`
- `P3_UCACHE=0`

See [Graphics glitch triage](GRAPHICS_GLITCH_TRIAGE.md) for the exact order and reporting workflow.
