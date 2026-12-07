# Supplied archive manifest

## Initial archive

The initial `patches.zip` contributed the original ARM64 build script, compatibility patch, DRM framebuffer-cache script, and early experiments. Those files remain in the repository.

## Latest archive: `NEWEST PATCHES SO FAR.zip`

The latest archive supplied on 2026-12-07 contains 27 files:

- `stream.sh`
- `drawsplit.sh`
- `fastdraw.sh`
- `ucache.sh`
- `fastvertex.sh`
- `layers.sh`
- `models.sh`
- `fast2d.sh`
- `upscale.sh`
- `render_scale.sh`
- `page_flip_v2.sh`
- `page_flip.sh`
- `apply_fb_cache.sh`
- `swap_timers.sh`
- `hud_buffers.sh`
- `vertex_cache.sh`
- `threads.sh`
- `mesh_timers.sh`
- `speed_test.sh`
- `fix_buttons.sh`
- `skip_movies.sh`
- `movie_test.sh`
- `build_r36s.sh`
- `dtx_diag_v2.sh`
- `dtx_diag.sh`
- `compact.sh`
- `p3fes-r36s-arm64.patch`

The script archive is an artifact collection, not an instruction to run every script. See `docs/EXPERIMENTS.md` for outcomes and `docs/ROADMAP.md` for current debugging priorities.

The shell scripts belong under `experiments/`, except `apply_fb_cache.sh` which belongs under `patches/`. The `.patch` file belongs under `patches/`.

No game ISO, BIOS, extracted game assets, proprietary files, or compiled game runtime should be committed.
