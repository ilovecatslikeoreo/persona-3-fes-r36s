#!/usr/bin/env bash
# Gives raylib's 2D drawing several vertex buffers to rotate through.
# Usage: bash hud_buffers.sh        (64 buffers)
#        bash hud_buffers.sh 1      (undo)
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
N="${1:-64}"
[[ "$N" =~ ^[0-9]+$ ]] && [ "$N" -ge 1 ] && [ "$N" -le 128 ] || { echo "ERROR: number must be 1-128" >&2; exit 1; }
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/hud.py" >/dev/null <<'PY'
import sys, re
p = sys.argv[1] + "/_deps/raylib-src/src/rlgl.h"
count = sys.argv[2]
s = open(p).read()
s, n = re.subn(r"(?m)^([ \t]*#define RL_DEFAULT_BATCH_BUFFERS[ \t]+)\d+", lambda m: m.group(1) + count, s)
if n != 1:
    raise SystemExit("unexpected source, nothing changed")
open(p, "w").write(s)
print("2D buffer count set to " + count)
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/hud.py /work/arm $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$N" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
