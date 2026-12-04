#!/usr/bin/env bash
# Makes Select (code 704) and Start (code 705) work.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/buttons.py" >/dev/null <<'PY'
p = "/work/arm/_deps/raylib-src/src/platforms/rcore_drm.c"
s = open(p).read()
if "[BTN_TRIGGER_HAPPY1]" in s:
    print("already applied")
    raise SystemExit(0)
size = "#define KEYMAP_SIZE KEY_ALS_TOGGLE"
anchor = "    [BTN_SELECT] = GAMEPAD_BUTTON_MIDDLE_LEFT,\n"
if s.count(size) != 1 or s.count(anchor) != 1:
    raise SystemExit("unexpected source, nothing changed")
s = s.replace(size, "#define KEYMAP_SIZE KEY_CNT")
s = s.replace(anchor, "    [BTN_TRIGGER_HAPPY1] = GAMEPAD_BUTTON_MIDDLE_LEFT,\n"
                      "    [BTN_TRIGGER_HAPPY2] = GAMEPAD_BUTTON_MIDDLE_RIGHT,\n" + anchor)
open(p, "w").write(s)
print("patched")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/buttons.py
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
