# Device and build notes

## Target device

- Device: R36S clone, reported board marking `G80CA-MB V1.2-20250422 Panel 8`
- OS: dArkOSen
- Architecture: aarch64
- CPU: 4 × Cortex-A35, up to 1.296 GHz
- GPU: Mali-G31, reported 520 MHz
- Graphics: GLES 3.2
- Display: 640 × 480
- Reported RAM: approximately 895 MB plus 512 MB swap
- Device SSH address used during development: `10.44.44.1` (local-network address; not a public endpoint)

Clone hardware may differ in panel, board, device tree, and driver.

## PC build environment

- Windows PC with WSL
- Debian Trixie chroot under `~/p3fes-r36s/trixie`
- Source tree: `/work/src` inside chroot
- ARM build tree: `/work/arm` inside chroot
- Target runtime build target: `ps2_runtime`
- Upstream commit: `c9134fed75c606c6dd21b3670f4e16eef41e343c`

## Build configuration

The supplied `build_r36s.sh` configures DRM, GLES, PIC, FFmpeg/LTO disabled, and the ARM build options. It expects local legally obtained game data and performs local extraction. No game data is included here.

**Do not rerun `experiments/build_r36s.sh` on the existing working tree.** It can recreate/reset parts of the source/build environment and lose later changes. Later runtime-only builds use the existing chroot and `cmake --build /work/arm --target ps2_runtime`.

## Current reported launcher environment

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
P3FES_RESOURCE_DIAG=1
```

Use `P3FES_RESOURCE_DIAG=1` while measuring and `0` for normal play. Three OpenMP threads performed slightly better than four in the recorded comparison. The native RenderWare path is required in the current setup; `P3FES_NATIVE_RW=0` was reported unusable because required components are x86-only.
