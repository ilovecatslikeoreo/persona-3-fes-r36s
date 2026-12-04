# Persona 3 FES on R36S — WIP / Experimental

> **WORK IN PROGRESS. NOT A FINISHED PORT. NOT A STABLE RELEASE.**

This repository records an unfinished attempt to run **Persona 3 FES Recompiled** on one R36S-class handheld setup. It is a device-specific engineering notebook: build notes, measured observations, patches, and experiments. Expect incomplete features, bugs, regressions, and changes that may only work on the exact tested hardware/software combination.

**This is not a claim that the whole game is playable.** A successful boot or a working scene does not establish full-game compatibility.

Upstream project: [frangarcj/p3fes-recompiled](https://github.com/frangarcj/p3fes-recompiled)

## Current snapshot

- A build and launch path was established for the tested R36S-class device.
- Text and background music were observed working.
- Movie playback showed a black output. The current workaround skips movie sequences; it does **not** repair movie playback.
- Voice playback is missing.
- Battle performance and full-game progression have not been verified.
- The latest DRM/GBM per-buffer framebuffer-cache safety patch is **not yet confirmed compiled or tested**.
- Performance measurements are preliminary and scene-specific.

## Preliminary performance

In one heavy scene, the observed rate moved from approximately **5.7 FPS to around 10 FPS** after the main renderer optimizations. This is a rough observation from a particular scene/device/build, not a benchmark, not an average, and not a promised frame rate.

## Repository map

- `docs/STATUS.md` — what works, what does not, and what remains unverified
- `docs/DEVICE_AND_BUILD.md` — hardware, software, build environment
- `docs/PERFORMANCE.md` — measured timings with caveats
- `docs/EXPERIMENTS.md` — chronological experiment record
- `docs/ROADMAP.md` — next work
- `patches/` — supplied source patch and framebuffer-cache patch script
- `experiments/` — supplied experiment/build scripts

## Reproducibility warning

Scripts are preserved from the supplied working archive. Some scripts assume the original WSL directory layout and an existing Debian Trixie chroot. They are **not** universal installers. Read each script before running it. In particular, `build_r36s.sh` removes and recreates parts of its build workspace; do not rerun it casually on a working tree containing later manual changes.

The framebuffer-cache script is preserved as an experimental artifact. The safety-adjusted source currently on the user's machine may differ from the script as archived. Do not treat this script as a validated final patch.

## Legal / project boundaries

This repository does not include the game ISO, executable, BIOS, extracted game assets, proprietary data, or compiled game binaries. Use your own legally obtained game data. This independent project is not affiliated with Atlus or the upstream maintainers.
