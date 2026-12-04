# Experiment history

> “Helped” means it improved the particular test scene or solved the specific observed issue. It is not a claim of broad correctness.

| Experiment | Change | Recorded outcome | Current interpretation |
|---|---|---|---|
| ARM64 / GLES build | Compatibility fixes, DRM target, GLES shader path, PIC; FFmpeg/LTO disabled | Build path established | Baseline device build |
| Movie test | Tried to resume host presentation and inspect decoded movie frames | Movie output remained black | Diagnostic experiment; did not solve movies |
| Skip movies | Marks movie sequences finished and resumes game flow | Worked as a workaround | Movie playback still unresolved |
| Button mapping | Maps evdev `BTN_TRIGGER_HAPPY1/2` to Select/Start; expands keymap | Reported working | Keep if matching device input codes |
| Buffer orphaning | Orphans a dynamic vertex buffer on full update | No improvement | Reverted / not retained |
| Mesh timers | Splits mesh upload and draw timing | Diagnostic value | Timing instrumentation retained in working tree |
| OpenMP threads | Parallelizes three vertex loops; uses `-fopenmp` and Cortex-A35 tuning | Helped; 3 threads slightly better than 4 | Retained in working setup |
| Vertex cache | Reuses unchanged, unskinned vertex data; can be disabled with `P3_VERTEX_CACHE=0` | Major improvement; no glitches observed in test | Retained, but needs broader scene testing |
| HUD buffer count | Raised raylib 2D batch buffers to 64 | No improvement | Reverted to 1 |
| Swap timers | Measures EGL swap, GBM lock/addfb, and DRM CRTC work | Identified expensive presentation path | Diagnostic instrumentation retained |
| GBM framebuffer cache | Caches DRM framebuffer IDs per GBM buffer | Latest safety-adjusted source not yet built/tested | Experimental / unverified |

## Notes

- `movie_test.sh` is a diagnostic experiment and is not a working movie fix.
- `skip_movies.sh` avoids the black movie output by skipping sequences; this is a feature loss.
- `speed_test.sh` and `hud_buffers.sh` represent experiments that did not help and were undone in the working configuration.
- The archived `apply_fb_cache.sh` is the patch script supplied in the ZIP. The current working source was later safety-adjusted manually; do not assume the archived script exactly reproduces the latest source.
