# Experiment scripts

These are the original scripts supplied in `patches.zip`, preserved as historical artifacts.

They assume the WSL path `~/p3fes-r36s/trixie` and an existing chroot/build tree. Several scripts modify source and immediately rebuild the runtime. Read them before use; do not run blindly.

- `build_r36s.sh` is a destructive bootstrap/rebuild workflow and can overwrite later work.
- `movie_test.sh` is diagnostic only.
- `skip_movies.sh` skips movies rather than fixing playback.
- `speed_test.sh` and `hud_buffers.sh` are failed/reverted performance experiments.
- `threads.sh` and `vertex_cache.sh` correspond to optimizations reported to help.
- `mesh_timers.sh` and `swap_timers.sh` add diagnostics.
