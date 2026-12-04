# Performance notes — preliminary measurements

> These are informal observations from one device and one demanding scene. They are not a controlled benchmark, do not represent average gameplay, and do not guarantee performance elsewhere.

## Overall observation

- Earlier heavy-scene result: approximately **5.7 FPS**
- After the main CPU-side renderer optimizations: approximately **10 FPS**
- Approximate frame time: **175 ms → 100 ms**

## Timing breakdown recorded

| Area | Earlier observation | Later observation |
|---|---:|---:|
| Mesh work | ~112 ms | ~38 ms |
| 2D screen draws | ~28 ms | ~27 ms |
| End-of-frame work | ~31 ms | ~33 ms |

Later end-of-frame breakdown:
- `eglSwapBuffers`: approximately 22 ms
- `drmModeSetCrtc`: approximately 9–11 ms

The values are approximate samples from diagnostic logs, not exact deterministic measurements. They may not sum perfectly due to measurement windows and timing variation.

## Vertex-cache observation

The vertex-cache diagnostics indicated roughly:
- 80% of submitted vertices reused
- 18% animated

The remainder and exact ratios depend on the scene and cache eligibility rules.

## Threading observation

- OpenMP vertex processing helped.
- Three threads performed slightly better than four on the tested device.
- The recorded launcher setting was `OMP_NUM_THREADS=3`.

## What this suggests

The biggest observed improvement came from avoiding repeated CPU-side vertex processing and reusing unchanged vertex data. Frame presentation remains a substantial cost. Further optimization should measure CPU mesh work, 2D draw submission, and display presentation separately rather than assuming the GPU is the only bottleneck.
