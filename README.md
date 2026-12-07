# Persona 3 FES on R36S — ACTIVE WIP

> **WORK IN PROGRESS. EXPERIMENTAL. NOT A FINISHED OR FULLY TESTED PORT.**

This repository documents an independent, device-specific effort to run [Persona 3 FES Recompiled](https://github.com/frangarcj/p3fes-recompiled) on an R36S-class handheld using the static-recompilation project.

Upstream source commit: `c9134fed75c606c6dd21b3670f4e16eef41e343c` (GPL-3.0).

**Do not treat this repository as a release or a claim of full-game compatibility.** It contains development notes and source-modification scripts. Expect regressions, incomplete features, visual glitches, and hardware-specific behavior.

## Current snapshot (user-reported, 2026-12-07)

- The game boots and reaches playable 3D scenes on the target device.
- **Voice playback now works** in the user's current setup.
- Background music and text work.
- Movie playback remains unresolved: movies decode/display black on the tested setup, so the current workaround skips movie sequences. This is not a movie fix.
- Performance in the same reported school test spot is approximately **20.5 FPS** at render scale 0.75 with shadows disabled. This is a scene-specific user measurement, not a benchmark or guaranteed frame rate.
- Current priority: investigate **graphical glitches first**, then continue graphics-performance work.
- Battles, Tartarus, town areas, saving/loading, and broad progression still need systematic testing.
- Every new patch remains untested on the handheld until the user reports a successful device test.

## Current launcher settings (reported)

```sh
PS2X_CALLBACK_STACK_TOP=0x100000
P3FES_NATIVE_RW=1
PS2X_HIDE_DEBUG_UI=1
P3_ONE_PASS=1
P3_RENDER_SCALE=0.75
P3FES_SHADOWS=0
P3_STREAM=0
OMP_NUM_THREADS=3
OMP_WAIT_POLICY=passive
P3FES_RESOURCE_DIAG=1  # use 0 for normal play
```

Visual-correctness switches to investigate if glitches occur include `P3_COMPACT`, `P3_ONE_PASS`, `P3FES_SHADOWS`, `P3_CACHE_LAYERS`, `P3_FAST_VERTEX`, `P3_RENDER_SCALE`, `P3_FASTDRAW`, and `P3_UCACHE`. Change one at a time in the same scene.

## Repository layout

- `docs/STATUS.md` — observed working features, known issues, and test coverage
- `docs/DEVICE_AND_BUILD.md` — target hardware and WSL/chroot build setup
- `docs/PERFORMANCE.md` — scene-specific measurements and bottlenecks
- `docs/EXPERIMENTS.md` — patch/experiment history and outcomes
- `docs/ROADMAP.md` — current graphics-glitch triage and future work
- `experiments/` — historical and current patch/build scripts
- `patches/` — source patches and DRM framebuffer-cache experiment

## Safety and reproducibility

- Do **not** rerun `build_r36s.sh` on the existing working tree: it can reset source/build state and discard later modifications.
- Scripts assume the user's existing WSL path `~/p3fes-r36s/trixie` and Debian Trixie arm64 chroot. Read each script before running it.
- Use one change/test at a time, keep backups, and mark every new change untested until confirmed on the R36S.
- The user builds locally and deploys their own runtime. Do not commit or distribute compiled game/recompiled game binaries, game ISOs, BIOS files, extracted game assets, or proprietary data.

## How to contribute / report a test

Record the exact scene, launcher variables, duration, visible issue, whether it follows an action, FPS/frame-time output, and relevant log lines. See [the current roadmap](docs/ROADMAP.md).

This is an independent community project and is not affiliated with Atlus or the upstream maintainers.
