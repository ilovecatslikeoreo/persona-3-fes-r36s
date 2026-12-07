#!/usr/bin/env bash
# Reuses still scenery that has a second effect layer. Needs vertex_cache.sh.
#   bash layers.sh         apply
#   bash layers.sh undo    remove
# Turn off without rebuilding: export P3_CACHE_LAYERS=0 in the launcher.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/layers.py" >/dev/null <<'PY'
import os, shutil, sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
bak = p + ".before-layers"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("layer cache removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-layers]" in s:
    print("already applied")
    raise SystemExit(0)

def replace(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip())
    s = s.replace(old, new)

replace("    detail::StaticVertexCacheKey reuseKey; // [p3-cache]\n",
        "    detail::StaticVertexCacheKey reuseKey; // [p3-cache]\n"
        "    std::vector<float> baseUv;             // [p3-layers] first layer, to put back after a second one\n"
        "    std::vector<unsigned char> baseColors;\n"
        "    bool dirtyUv = false, dirtyColors = false;\n")
replace("const bool cacheable = cacheOn && !part.skinned && !dualOn && !envOn;",
        "static const bool layersOn = [] { const char *v = std::getenv(\"P3_CACHE_LAYERS\"); return !v || *v != '0'; }();\n"
        "                const bool cacheable = cacheOn && !part.skinned && (layersOn || (!dualOn && !envOn));")
replace("                if (reuse)\n                    g_split.reused += part.sourceVertices.size();\n                else\n",
        """                if (reuse)
                {
                    g_split.reused += part.sourceVertices.size();
                    if (part.dirtyUv)
                        splitUpload(part.mesh, 1, part.baseUv.data(),
                                    static_cast<int>(part.baseUv.size() * sizeof(float)), 0);
                    if (part.dirtyColors)
                    {
                        part.shadedColors = part.baseColors;
                        splitUpload(part.mesh, 3, part.shadedColors.data(), static_cast<int>(part.shadedColors.size()), 0);
                    }
                    part.dirtyUv = part.dirtyColors = false;
                }
                else
""")
replace("static_cast<int>(part.shadedColors.size()), 0);\n                }\n                diffuse.color = WHITE;\n",
        "static_cast<int>(part.shadedColors.size()), 0);\n"
        "                part.dirtyUv = part.dirtyColors = false;\n"
        "                if (cacheable)\n"
        "                {\n"
        "                    part.baseUv.assign(part.mesh.texcoords, part.mesh.texcoords + part.mesh.vertexCount * 2);\n"
        "                    part.baseColors = part.shadedColors;\n"
        "                }\n"
        "                }\n                diffuse.color = WHITE;\n")
replace("                    diffuse.texture = dualTexture->second;\n",
        "                    part.dirtyUv = true;\n                    diffuse.texture = dualTexture->second;\n")
replace("                    diffuse.texture = envTexture->second;\n",
        "                    part.dirtyUv = part.dirtyColors = true;\n                    diffuse.texture = envTexture->second;\n")
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("layer cache added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/layers.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
