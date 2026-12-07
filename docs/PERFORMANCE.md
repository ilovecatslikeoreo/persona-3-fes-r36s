# Performance notes — preliminary, scene-specific

> Measurements below are user-reported observations from one R36S-class device and a particular school-area test. They are not a controlled benchmark, average gameplay rate, or promise of performance elsewhere.

## Current school-area result

Test conditions reported: school spot, shadows disabled, render scale 0.75.

- Earlier in this phase: approximately 11 FPS.
- Current result: approximately **20.5 FPS**.
- Approximate frame time: **48.5 ms**.

## Recorded current breakdown

| Component | Approximate time |
|---|---:|
| Mesh work | 35.5 ms |
| 2D work | 2.6–2.7 ms |
| End-of-frame / presentation | ~9 ms |
| Total frame | ~48.5 ms |

The timings are approximate diagnostic samples. Their sums may differ slightly due to sampling windows and measurement variation.

## Main recorded improvement

The largest recent gain came from the compact-model experiment: reported vertices processed fell from approximately **13 million to 3.7 million per 5 seconds** in the measured scene.

Remaining model-side observations:

- Approximately 21,700 model-piece draws per 5 seconds.
- Approximately 66 microseconds per piece draw.
- Vertex loop around 8 ms.
- Upload work around 4–5 ms.

Changing render resolution did not materially change model draw time in the tested measurements, suggesting the remaining model submission cost is not primarily pixel fill-rate limited. This is an interpretation of the current measurements, not a universal GPU diagnosis.

## Active/retained performance work (reported)

- OpenMP vertex loops, with `OMP_NUM_THREADS=3`; four threads were slightly worse in the tested scene.
- Vertex cache for unchanged static vertex data.
- Compact model-piece vertex data.
- Fast 2D path using a dedicated streaming VBO: reported 2D draw cost improved from ~33 ms to ~2.6 ms.
- Fast vertex path, layer reuse, leaner draw path, uniform cache, and one-pass option are listed in the current working configuration.

## Diagnostics

With `P3FES_RESOURCE_DIAG=1`, useful log extraction:

```sh
grep -aE "native-present\\] fps|native-host\\] frames|mesh-split|vertex-cpu|vertex-cache|2d-split|swap-split|draw-split" /roms/ports/p3fes/log.txt | tail -n 18
```

The log is overwritten on each launch. For graphical glitches, collect the exact scene and the last 40 lines at the glitch spot as described in [Graphics glitch triage](GRAPHICS_GLITCH_TRIAGE.md).

## Next performance ideas — NOT STARTED

Only pursue these after visual correctness is understood:

1. Measure one-off frame-time spikes and shader/texture upload activity before considering startup warm-up or a program-binary cache. Warm-up is not expected to improve steady-state FPS.
2. Consider merging draws with shared texture/state; estimated benefit is speculative and implementation risk is higher.
3. Consider GPU skinning only after profiling; benefit is uncertain and risk is higher.
4. Compare libmali with Panfrost only if dArkOS offers a built-in, reversible driver switch. No manual driver replacement is recommended.
