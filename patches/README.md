# Patch artifacts

- `p3fes-r36s-arm64.patch` — supplied ARM64/GLES compatibility patch for the recorded upstream source revision.
- `apply_fb_cache.sh` — experimental DRM/GBM per-buffer framebuffer-cache patch script.

## Important status

The framebuffer-cache patch is not part of the current confirmed graphics optimization baseline. The archived script may not include the later manual safety adjustments made in the user's local working tree. It must be reviewed, rebuilt, and tested on the handheld before being called validated.

These are source modifications, not prebuilt binaries. Review diffs and make backups before applying. Do not run the destructive bootstrap script on the existing working tree.
