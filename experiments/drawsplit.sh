#!/usr/bin/env bash
# Diagnostic: draw time for pieces with and without a data upload just before. Needs fastdraw.sh.
#   bash drawsplit.sh         apply
#   bash drawsplit.sh undo    remove
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/drawsplit.py" >/dev/null <<'PY'
import os, shutil, sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
bak = p + ".before-drawsplit"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("draw split timers removed")
    raise SystemExit(0)
s = open(p).read()
if "[draw-split]" in s:
    print("already applied")
    raise SystemExit(0)
def rep(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip()[:60])
    s = s.replace(old, new)
rep("inline void splitUpload(::Mesh mesh, int index, const void *data, int size, int offset)\n{\n",
    "static bool g_p3Dirty = false;\nstatic double g_p3Time[2] = {0.0, 0.0};\nstatic unsigned long long g_p3Count[2] = {0u, 0u}, g_p3Verts[2] = {0u, 0u};\n"
    "inline void splitUpload(::Mesh mesh, int index, const void *data, int size, int offset)\n{\n    g_p3Dirty = true;\n")
rep("    g_split.draw += now - start;\n",
    "    g_split.draw += now - start;\n    { const int k = g_p3Dirty ? 1 : 0; g_p3Time[k] += now - start; ++g_p3Count[k]; g_p3Verts[k] += static_cast<unsigned long long>(mesh.vertexCount); g_p3Dirty = false; }\n")
rep("        g_split = {};\n        g_split.last = now;\n",
    "        for (int k = 0; k < 2; ++k)\n"
    "            std::fprintf(stderr, \"[draw-split] %s: draws=%llu total=%.0fms per-draw=%.0fus avg-verts=%llu\\n\", k ? \"after-upload\" : \"no-upload   \",\n"
    "                         g_p3Count[k], g_p3Time[k] * 1000.0, g_p3Count[k] ? g_p3Time[k] * 1e6 / g_p3Count[k] : 0.0,\n"
    "                         g_p3Count[k] ? g_p3Verts[k] / g_p3Count[k] : 0ull);\n"
    "        g_p3Time[0] = g_p3Time[1] = 0.0; g_p3Count[0] = g_p3Count[1] = g_p3Verts[0] = g_p3Verts[1] = 0u;\n"
    "        g_split = {};\n        g_split.last = now;\n")
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("draw split timers added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/drawsplit.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
