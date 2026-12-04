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

These details describe the tested unit only. R36S clones can differ in panel, board, device tree, and drivers.

## PC build environment

- Windows PC with WSL
- Debian Trixie chroot under `~/p3fes-r36s/trixie`
- Source tree: `/work/src` inside chroot
- ARM build tree: `/work/arm` inside chroot
- Cross compiler: aarch64-linux-gnu toolchain
- Target runtime build target used for later experiments: `ps2_runtime`
- Upstream commit recorded by the build script: `c9134fed75c606c6dd21b3670f4e16eef41e343c`

## Build configuration recorded

The supplied `build_r36s.sh` configures:
- DRM platform
- OpenGL ES 2 / GLES3 shader path
- position-independent code
- FFmpeg disabled
- LTO disabled
- debug UI disabled
- recompilation and analyzer disabled for the ARM build

The script expects a legally obtained game ISO as a local input, verifies a specific executable hash, and extracts required files locally. No game data is included in this repository.

## Important warning about the build script

`experiments/build_r36s.sh` is the original supplied script, not a polished general-purpose installer. It deletes/recreates parts of `~/p3fes-r36s` and checks out the recorded upstream commit. It can overwrite later work. Do not rerun it over an existing working tree unless you have a separate backup and intend to recreate the environment.

Later runtime-only rebuilds were performed inside the existing chroot with a private mount namespace and `cmake --build /work/arm --target ps2_runtime`. This is distinct from rerunning the full bootstrap script.

## Launcher environment recorded

The development launcher used:
- `PS2X_CALLBACK_STACK_TOP=0x100000`
- `P3FES_NATIVE_RW=1`
- `PS2X_HIDE_DEBUG_UI=1`
- `OMP_NUM_THREADS=3`
- `OMP_WAIT_POLICY=passive`
- `P3FES_RESOURCE_DIAG=1` for resource/timing diagnostics during investigation

Remove diagnostic environment settings for normal testing where appropriate. Three OpenMP threads performed better than four in the recorded comparison.
