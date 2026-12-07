#!/usr/bin/env bash
# TEST: P3_RENDER_SCALE=0.5 draws the picture smaller, in the bottom-left corner.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/scale.py" >/dev/null <<'PY'
import sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
s = open(p).read()
if "[p3-scale]" in s:
    print("already applied")
    raise SystemExit(0)
mark = "struct FitViewport\n{"
if s.count(mark) != 1 or "GetRenderWidth()" not in s or "GetRenderHeight()" not in s:
    raise SystemExit("unexpected source, nothing changed")
s = s.replace("GetRenderWidth()", "p3RenderWidth()").replace("GetRenderHeight()", "p3RenderHeight()")
helpers = """// [p3-scale] TEST: draw the picture smaller (P3_RENDER_SCALE=0.5) to see if the GPU is the limit.
inline float p3Scale()
{
    static const float scale = [] {
        const char *value = std::getenv("P3_RENDER_SCALE");
        const float v = value ? static_cast<float>(std::atof(value)) : 1.0f;
        const float used = (v >= 0.25f && v <= 1.0f) ? v : 1.0f;
        std::fprintf(stderr, "[p3-scale] render scale %.2f\\n", used);
        return used;
    }();
    return scale;
}
inline int p3RenderWidth() { return static_cast<int>(GetRenderWidth() * p3Scale()); }
inline int p3RenderHeight() { return static_cast<int>(GetRenderHeight() * p3Scale()); }

"""
s = s.replace(mark, helpers + mark)
open(p, "w").write(s)
print("render scale test added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/scale.py /work/src
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
