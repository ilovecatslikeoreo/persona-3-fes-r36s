#!/usr/bin/env bash
# Splits the per-vertex animation and lighting math across CPU cores (OpenMP).
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/threads.py" >/dev/null <<'PY'
import sys
base = sys.argv[1]
p = base + "/p3fes/native_renderer/renderer_raylib.cpp"
c = base + "/p3fes/native_renderer/CMakeLists.txt"
s = open(p).read()
if "[p3-threads]" in s:
    print("already applied")
    raise SystemExit(0)
loop = "for (std::size_t i = 0; i < part.sourceVertices.size(); ++i)\n"
lines = s.split("\n")
hits = [n for n, line in enumerate(lines) if line.strip() == loop.strip()]
if len(hits) != 3:
    raise SystemExit("unexpected source, nothing changed")
for n in reversed(hits):
    pad = lines[n][:len(lines[n]) - len(lines[n].lstrip())]
    lines.insert(n, pad + "#pragma omp parallel for schedule(static) if (part.sourceVertices.size() > 256u) // [p3-threads]")
cm = open(c).read()
anchor = "    target_link_libraries(p3fes_native_renderer_desktop PUBLIC raylib)\n"
if cm.count(anchor) != 1:
    raise SystemExit("unexpected build file, nothing changed")
cm = cm.replace(anchor, anchor +
    "    target_compile_options(p3fes_native_renderer_desktop PRIVATE -fopenmp -mcpu=cortex-a35)\n"
    "    target_link_libraries(p3fes_native_renderer_desktop PUBLIC -fopenmp)\n")
open(p, "w").write("\n".join(lines))
open(c, "w").write(cm)
print("patched")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/threads.py /work/src
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
