#!/usr/bin/env bash
# Skips repeated identical shader-uniform updates for model/2D draws.
#   bash ucache.sh         apply
#   bash ucache.sh undo    remove
# Turn off without rebuilding: export P3_UCACHE=0 in the launcher.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/ucache.py" >/dev/null <<'PY'
import os, shutil, sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
bak = p + ".before-ucache"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("uniform cache removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-ucache]" in s:
    print("already applied")
    raise SystemExit(0)
old = """        if (!m_stateShaderReady)
            return;
        const int alphaEnabled = alpha.enabled ? 1 : 0;
        const int function = alpha.function & 0x7u;
        const int reference = alpha.reference;
        const int fogEnabled = fog.enabled ? 1 : 0;
        const int gouraud = gouraudShading ? 1 : 0;
        const float fogColor[3]{fog.color[0] / 255.0f, fog.color[1] / 255.0f, fog.color[2] / 255.0f};
"""
new = old + """        // [p3-ucache] Skip the 27 GL calls when none of the values changed since the last call.
        // The program keeps its uniforms, and every writer goes through this function. P3_UCACHE=0 disables.
        {
            struct Last { int a, f, r, fe, g, fc; float st, en, col[3]; };
            static Last last{};
            static bool valid = false;
            static const bool on = [] { const char *v = std::getenv("P3_UCACHE"); return !v || *v != '0'; }();
            Last now{};
            now.a = alphaEnabled; now.f = function; now.r = reference; now.fe = fogEnabled; now.g = gouraud;
            now.fc = fogCoordMode; now.st = fog.start; now.en = fog.end;
            now.col[0] = fogColor[0]; now.col[1] = fogColor[1]; now.col[2] = fogColor[2];
            if (on && valid && std::memcmp(&now, &last, sizeof(Last)) == 0)
                return;
            last = now;
            valid = true;
        }
"""
if s.count(old) != 1:
    raise SystemExit("unexpected source, nothing changed")
s = s.replace(old, new)
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("uniform cache added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/ucache.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
