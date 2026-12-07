# Experiment and patch scripts

These scripts are historical working artifacts supplied by the project author. They target the author's WSL layout at `~/p3fes-r36s/trixie` and an existing Debian Trixie arm64 chroot. They are not generic installers.

**Read every script before running it.** Use one change at a time, retain backups, and treat a successful cross-compile as separate from a successful R36S device test.

## Script inventory

- Build / baseline: `build_r36s.sh`, `fix_buttons.sh`, `skip_movies.sh`, `movie_test.sh`
- Diagnostics: `mesh_timers.sh`, `swap_timers.sh`, `drawsplit.sh`, `dtx_diag.sh`, `dtx_diag_v2.sh`
- CPU / geometry: `threads.sh`, `vertex_cache.sh`, `compact.sh`, `fastvertex.sh`, `models.sh`, `layers.sh`
- Draw / upload / presentation: `fast2d.sh`, `fastdraw.sh`, `ucache.sh`, `stream.sh`, `render_scale.sh`, `upscale.sh`, `page_flip.sh`, `page_flip_v2.sh`
- Historical / no-gain tests: `speed_test.sh`, `hud_buffers.sh`

The DRM framebuffer-cache script is stored under `patches/apply_fb_cache.sh`.

## Important warnings

- `build_r36s.sh` can reset/recreate source or build state. **Do not rerun it on the current working tree.**
- `stream.sh` had no performance gain; keep `P3_STREAM=0`.
- `speed_test.sh` and `hud_buffers.sh` were no-gain/reverted experiments.
- Some visual optimizations have runtime disable switches. See `docs/EXPERIMENTS.md` and `docs/ROADMAP.md`.
- The archive preserves the scripts as supplied; it does not prove every script matches the latest manually edited local source.
