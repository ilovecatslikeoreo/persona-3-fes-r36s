# Patch artifacts

- `p3fes-r36s-arm64.patch` — supplied ARM64/GLES compatibility patch against the recorded upstream source.
- `apply_fb_cache.sh` — supplied script that modifies raylib's DRM/GBM framebuffer handling.

## Important status

The framebuffer-cache script is an experimental artifact. The user's current local `rcore_drm.c` was subsequently safety-adjusted, and the latest state has not yet been confirmed compiled or tested. The script in this repository should not be assumed to reproduce that later manual safety-adjusted state exactly.

Review diffs and make backups before applying any patch. These are source modifications, not prebuilt binaries.
