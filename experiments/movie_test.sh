#!/usr/bin/env bash
# Movie test build: let the PS2 graphics path draw during movies, and log what each movie frame contains.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/src" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/movie.py" >/dev/null <<'PY'
p = "/work/src/ps2xRuntime/src/lib/game_overrides/p3fes_renderware.cpp"
s = open(p).read()
if "[movie-test]" in s:
    raise SystemExit("already applied")

def replace(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, not changed: " + old)
    s = s.replace(old, new)

replace("""        if (!decodeGsResidentRaster(runtime, rdram, raster, texture))
            return false;
        ++revision;
""", """        static unsigned tick = 0u;
        const bool report = (tick++ % 60u) == 0u;
        if (!decodeGsResidentRaster(runtime, rdram, raster, texture))
        {
            if (report)
                std::fprintf(stderr, "[movie-test] decode FAILED raster=0x%08X\\n", raster);
            return false;
        }
        if (report)
        {
            size_t lit = 0u;
            for (size_t i = 0u; i + 3u < texture.rgba.size(); i += 4u)
                if (texture.rgba[i] | texture.rgba[i + 1u] | texture.rgba[i + 2u])
                    ++lit;
            std::fprintf(stderr, "[movie-test] frame %ux%u non-black pixels=%zu\\n",
                         static_cast<unsigned>(texture.width), static_cast<unsigned>(texture.height), lit);
        }
        ++revision;
""")
s = s.replace("setHostPresentationPaused(activeMovie);", "setHostPresentationPaused(false);")
replace("""            p3fes_native_present::setHostPresentationPaused(false);
            if (activeMovie)
""", """            p3fes_native_present::setHostPresentationPaused(false);
            ps2x::gs::setPrimitiveRasterSuppressed(!activeMovie);
            if (activeMovie)
""")
if "gs_draw_control.h" not in s:
    i = s.index("#include ")
    s = s[:i] + '#include "../gs/gs_draw_control.h"\n' + s[i:]
open(p, "w").write(s)
print("patched")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/movie.py
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
