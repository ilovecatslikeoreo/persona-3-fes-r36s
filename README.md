# Persona 3 FES on R36S — WIP / Experimental

> **WORK IN PROGRESS. NOT A FINISHED PORT. NOT A RELEASE.**

This repository documents an ongoing, device-specific attempt to run [Persona 3 FES Recompiled](https://github.com/frangarcj/p3fes-recompiled) on an R36S-class handheld. It is an engineering notebook containing build notes, diagnostic tools, patch scripts, measured observations, and unresolved problems. Expect visual bugs, regressions, incomplete game coverage, and hardware-specific behavior.

**Do not interpret a successful boot, a working school scene, or decent performance in one test area as proof that the full game is playable.** Battles, Tartarus, town areas, saving/loading, and full progression are not fully verified.

Upstream source commit: `c9134fed75c606c6dd21b3670f4e16eef41e343c`  
Upstream license: GPL-3.0.  
Target: R36S clone, board/panel label `G80CA-MB V1.2-20250422 Panel 8`.

## Current project snapshot — 2026-12-07

- The port boots and runs gameplay on the target handheld.
- Background music and voice playback are reported working.
- Movie playback remains unresolved: movies produce black output, and the current workaround skips movie sequences.
- Performance in the tested school spot is approximately **20.5 FPS** at render scale 0.75 with shadows disabled (about 48.5 ms/frame). This is a single-scene observation, not an average or guarantee.
- Current priority is **graphical correctness first**, then further graphics performance.
- Some graphical glitches have been observed, but their exact scene, appearance, and trigger are not yet recorded. See [Graphics glitch triage](docs/GRAPHICS_GLITCH_TRIAGE.md).
- Many optimizations are active in the working setup, but broad compatibility has not been established.

## Current launcher configuration

Reported current settings:

```ini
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

The launcher is `/roms/ports/Persona 3 FES.sh`; game directory is `/roms/ports/p3fes`; runtime log is `/roms/ports/p3fes/log.txt`.

## Repository map

- `WIP.md` — project maturity warning
- `docs/STATUS.md` — current known-good, missing, and untested areas
- `docs/DEVICE_AND_BUILD.md` — hardware and build environment
- `docs/PERFORMANCE.md` — current measurements and bottleneck observations
- `docs/EXPERIMENTS.md` — experiment history and recorded outcomes
- `docs/ROADMAP.md` — next work
- `docs/GRAPHICS_GLITCH_TRIAGE.md` — one-switch-at-a-time visual regression workflow
- `experiments/` — build, diagnostic, and renderer experiment scripts
- `patches/` — patch artifacts and framebuffer-cache experiment

## Workflow and safety

- Make one change/test at a time and compare the same scene.
- Every new patch remains **UNTESTED** until the user reports a successful build and on-device result.
- Scripts assume the user's existing WSL/chroot layout. Read them before running.
- **Do not rerun `build_r36s.sh` on the existing working tree**: it can reset source/build state and discard later changes.
- Do not distribute compiled game code, game data, BIOS files, ISOs, extracted assets, or proprietary content. This repository is for source-side notes and user-run patch scripts only.

## Legal / project boundaries

This is an independent community project and is not affiliated with Atlus or the upstream project maintainers. The upstream project is GPL-3.0; see its repository for the authoritative license and source. No game ISO, BIOS, extracted game assets, or compiled game binaries belong in this repository.
