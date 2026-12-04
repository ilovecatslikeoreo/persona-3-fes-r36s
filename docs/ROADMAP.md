# Roadmap — investigation priorities

Everything below is proposed work, not completed work.

1. **Build and test the framebuffer-cache safety patch.** First rebuild only `ps2_runtime`; do not flash anything until the build succeeds. Then test repeated scene transitions and clean shutdown on-device.
2. **Compare presentation timing.** Re-measure EGL swap, GBM buffer locking, and DRM modesetting before and after the cache patch.
3. **Investigate movie presentation.** The current skip workaround is not a solution; movie decoding and display need separate diagnosis.
4. **Investigate missing voice audio.** Keep voice playback distinct from background music, which is observed working.
5. **Test battles and progression.** Record exact scenes, stability, audio, controls, and performance. Avoid claiming full-game compatibility until a substantial playthrough has been completed.
6. **Check visual correctness of the vertex cache.** Test animated characters, material changes, UV transforms, dual/environment passes, and scene transitions.
7. **Document device variance.** Record panel/board revision, OS image, kernel, driver, and build commit for any additional R36S unit.

## Reporting format for future tests

For each test, record:
- date and source commit
- device board and panel revision
- OS/kernel/driver
- exact scene or menu
- build flags and environment variables
- test duration
- FPS/frame-time method
- visible glitches, crashes, audio state, and logs
- whether the result was reproduced
