# Script archive inventory

The latest user-supplied archive, `NEWEST PATCHES SO FAR.zip`, contains 27 files:

```
stream.sh
drawsplit.sh
fastdraw.sh
ucache.sh
fastvertex.sh
layers.sh
models.sh
fast2d.sh
upscale.sh
render_scale.sh
page_flip_v2.sh
page_flip.sh
apply_fb_cache.sh
swap_timers.sh
hud_buffers.sh
vertex_cache.sh
threads.sh
mesh_timers.sh
speed_test.sh
fix_buttons.sh
skip_movies.sh
movie_test.sh
build_r36s.sh
dtx_diag_v2.sh
dtx_diag.sh
compact.sh
p3fes-r36s-arm64.patch
```

This list is an archive inventory, not a claim that every script is currently active or should be run. See [experiment outcomes](EXPERIMENTS.md). In particular, the build bootstrap is destructive on an existing working tree, the stream experiment showed no gain, and the framebuffer-cache patch remains unverified.

The repository's `experiments/` directory should contain the shell scripts except `apply_fb_cache.sh`, which belongs in `patches/`. The compatibility `.patch` file belongs in `patches/`.
