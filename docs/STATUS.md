# Status — WIP

> **Status is experimental. The project is incomplete and should not be described as a finished port.**

## Observed working

- The application has been built for the target aarch64 / DRM / GLES setup.
- Text rendering and background music were observed working.
- The Start and Select mappings were corrected using the supplied evdev mapping experiment.
- Skipping movie sequences worked as a workaround for movie playback that otherwise produced a black output.
- OpenMP vertex-loop parallelization improved performance in the tested scene.
- Reusing unchanged, unskinned vertex data produced a substantial improvement in the tested scene; no visual glitches were reported during the observation period.

## Known missing or incomplete

- **Movies:** movie playback is black on the tested setup. The workaround skips movies, so movie presentation remains unresolved.
- **Voices:** voice playback is missing.
- **Battles:** not sufficiently tested.
- **Full-game compatibility:** not established. Do not infer this from booting or reaching one scene.
- **Performance:** still low in demanding scenes; measurements are scene-specific.
- **Framebuffer cache:** the DRM/GBM per-buffer cache patch is not yet confirmed built or tested after the safety changes.

## Test matrix

| Area | Current evidence | Status |
|---|---|---|
| Build for target | Build completed previously | Observed |
| Launch | Runs on the target device | Observed |
| Text | Working in tested gameplay | Observed |
| Background music | Working in tested gameplay | Observed |
| Voice audio | Missing | Known issue |
| FMV / movies | Black output; workaround skips sequences | Unresolved |
| Start / Select | Mapping fix applied and reported working | Observed |
| Heavy-scene performance | Roughly 5.7 → ~10 FPS in one scene | Preliminary |
| Battles | No reliable test record | Untested |
| Full playthrough | Not completed / not established | Untested |
| Latest framebuffer cache | Not compiled/tested in latest state | Untested |

“Observed” means reported in the working notes for this particular setup; it does not mean independently reproduced or tested across devices.
