#!/usr/bin/env bash
# Speed test: give the GPU a fresh vertex buffer on each full update instead of overwriting one in use.
# Usage: bash speed_test.sh        (apply)
#        bash speed_test.sh undo   (revert)
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-apply}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/speed.py" >/dev/null <<'PY'
import sys
p = "/work/arm/_deps/raylib-src/src/rlgl.h"
s = open(p).read()
old = """    glBindBuffer(GL_ARRAY_BUFFER, id);
    glBufferSubData(GL_ARRAY_BUFFER, offset, dataSize, data);
"""
new = """    glBindBuffer(GL_ARRAY_BUFFER, id);
    if (offset == 0) glBufferData(GL_ARRAY_BUFFER, dataSize, data, GL_DYNAMIC_DRAW); // [p3-orphan]
    else glBufferSubData(GL_ARRAY_BUFFER, offset, dataSize, data);
"""
a, b = (new, old) if sys.argv[1] == "undo" else (old, new)
if s.count(b) == 1 and s.count(a) == 0:
    print("nothing to do")
elif s.count(a) == 1:
    open(p, "w").write(s.replace(a, b))
    print("changed")
else:
    raise SystemExit("unexpected source, nothing changed")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/speed.py $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$([ "$MODE" = undo ] && echo undo || echo apply)" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
