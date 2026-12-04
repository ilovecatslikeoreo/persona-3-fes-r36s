#!/usr/bin/env bash
# Undoes hud_buffers.sh and times the three parts of putting a frame on screen.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/arm" ] && [ -f "$ROOT/work/hud.py" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/swap.py" >/dev/null <<'PY'
import sys
p = sys.argv[1] + "/_deps/raylib-src/src/platforms/rcore_drm.c"
s = open(p).read()
if "[swap-split]" in s:
    print("already applied")
    raise SystemExit(0)

def replace(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip())
    s = s.replace(old, new)

replace("    eglSwapBuffers(platform.device, platform.surface);\n",
        "    static double eglSum = 0.0, lockSum = 0.0, crtcSum = 0.0; // [swap-split]\n"
        "    static int swaps = 0;\n"
        "    const double t0 = GetTime();\n"
        "    eglSwapBuffers(platform.device, platform.surface);\n"
        "    const double t1 = GetTime();\n")
replace("    result = drmModeSetCrtc(platform.fd, platform.crtc->crtc_id, fb,",
        "    const double t2 = GetTime();\n"
        "    result = drmModeSetCrtc(platform.fd, platform.crtc->crtc_id, fb,")
replace('drmModeSetCrtc() failed with result: %d", result);\n\n    if (platform.prevFB)',
        'drmModeSetCrtc() failed with result: %d", result);\n'
        "    eglSum += t1 - t0; lockSum += t2 - t1; crtcSum += GetTime() - t2;\n"
        "    if (++swaps == 50)\n"
        "    {\n"
        '        fprintf(stderr, "[swap-split] per frame ms: eglSwap=%.1f lock+addfb=%.1f setcrtc=%.1f\\n",\n'
        "                eglSum * 20.0, lockSum * 20.0, crtcSum * 20.0);\n"
        "        eglSum = lockSum = crtcSum = 0.0;\n"
        "        swaps = 0;\n"
        "    }\n\n"
        "    if (platform.prevFB)")
s = s.replace("void SwapScreenBuffer(void)\n{", "double GetTime(void);\nvoid SwapScreenBuffer(void)\n{", 1)
open(p, "w").write(s)
print("patched")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/hud.py /work/arm 1
        python3 -I /work/swap.py /work/arm
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
