# Graphics performance — preliminary user measurements

> Measurements below are informal, scene-specific observations from the user's R36S clone. They are not controlled benchmarks, averages, or guaranteed FPS.

Last updated: 2026-12-07.

## Current reference point

- Test location: school scene / same reported spot.
- Current reported performance: approximately **20.5 FPS**.
- Render scale: `P3_RENDER_SCALE=0.75`.
- Shadows: disabled with `P3FES_SHADOWS=0`.
- This is the current comparison point for future tests. Keep scene, camera, settings, and measurement method consistent.

Earlier project notes recorded a heavy-scene improvement from roughly 5.7 FPS to roughly 10 FPS after initial renderer optimizations. Later work (including compact geometry and faster 2D submission) raised the school-spot result to around 20.5 FPS. These figures come from different project stages/scenes and must not be compared as if they were one controlled benchmark series.

## Earlier timing observations

The earlier heavy-scene diagnostics recorded approximate frame time moving from 175 ms to 100 ms:
- Mesh work: ~112 ms to ~38 ms.
- 2D screen draws: ~28 ms to ~27 ms before the later fast2d optimization.
- End-of-frame work: ~31 ms to ~33 ms.
- EGL swap: ~22 ms.
- DRM CRTC modeset: ~9–11 ms.

Later fast2d work reportedly reduced 2D work from about 33 ms to about 2.6–2.7 ms. These are observations from different experiment stages; do not combine them into a synthetic frame breakdown.

## School-scene model cost (latest supplied notes)

- Approximately 21,700 model-piece draws per 5 seconds at roughly 66 microseconds each.
- Vertex loop: approximately 8 ms.
- Uploads: approximately 4–5 ms.
- Compact geometry reduced processed vertices from approximately 13 million to 3.7 million per 5-second diagnostic window.
- Resolution changes reportedly do not materially change model draw time, suggesting the model CPU submission path is a significant cost in this scene. This is an interpretation, not proof that the GPU is never a bottleneck.

## Useful diagnostic command (run over SSH on the R36S)

```sh
grep -aE "native-present\\] fps|native-host\\] frames|mesh-split|vertex-cpu|vertex-cache|2d-split|swap-split|draw-split" /roms/ports/p3fes/log.txt | tail -n 18
```

For a glitch report, also capture:

```sh
tail -n 40 /roms/ports/p3fes/log.txt
```

Use `P3FES_RESOURCE_DIAG=1` while measuring and `P3FES_RESOURCE_DIAG=0` for normal play.
