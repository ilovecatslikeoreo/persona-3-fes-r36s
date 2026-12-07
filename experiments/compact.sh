#!/usr/bin/env bash
# Each model piece keeps only the vertices it uses (less animation, lighting, upload and GPU work).
#   bash compact.sh         apply
#   bash compact.sh undo    remove
# Turn off without rebuilding: export P3_COMPACT=0 in the launcher.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/compact.py" >/dev/null <<'PY'
import os, shutil, sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
bak = p + ".before-compact"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("compact pieces removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-compact]" in s:
    print("already applied")
    raise SystemExit(0)
start_mark = "            DrawPart part;\n            part.materialIndex = submesh.materialIndex;\n"
end_mark = "            parts.push_back(std::move(part));\n"
a = s.find(start_mark)
b = s.find(end_mark, a)
if s.count(start_mark) != 1 or s.count(end_mark) != 1 or a < 0 or b < a:
    raise SystemExit("unexpected source, nothing changed")
block = s[a:b]
if block.count("source.vertices") < 6:
    raise SystemExit("unexpected source (vertex uses), nothing changed")
block = block.replace("source.vertices", "p3Verts")
prefix = """            // [p3-compact] A piece only needs the vertices its own triangles use, not a copy of the whole model's.
            // P3_COMPACT=0 keeps the old full copy. Triangles are drawn identically.
            std::vector<Vertex> p3Verts;
            {
                static const bool compactOn = [] { const char *v = std::getenv("P3_COMPACT"); return !v || *v != '0'; }();
                if (!compactOn)
                    p3Verts = source.vertices;
                else
                {
                    std::vector<std::uint32_t> remap(source.vertices.size(), 0xFFFFFFFFu);
                    p3Verts.reserve(indices.size() < source.vertices.size() ? indices.size() : source.vertices.size());
                    for (std::uint16_t &index : indices)
                    {
                        if (index >= source.vertices.size())
                        {
                            error = "mesh index is outside the vertex list";
                            discardParts();
                            return false;
                        }
                        if (remap[index] == 0xFFFFFFFFu)
                        {
                            remap[index] = static_cast<std::uint32_t>(p3Verts.size());
                            p3Verts.push_back(source.vertices[index]);
                        }
                        index = static_cast<std::uint16_t>(remap[index]);
                    }
                }
            }
"""
s = s[:a] + prefix + block + s[b:]
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("compact pieces added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/compact.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
