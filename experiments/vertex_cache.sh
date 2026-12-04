#!/usr/bin/env bash
# Reuses vertex data for parts that have not changed since the last frame.
# Turn off without rebuilding: export P3_VERTEX_CACHE=0 in the launcher.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/cache.py" >/dev/null <<'PY'
import sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
s = open(p).read()
if "[p3-cache]" in s:
    print("already applied")
    raise SystemExit(0)

def replace(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip())
    s = s.replace(old, new)

replace("    detail::StaticVertexCacheKey diagKey; // P3FES_CACHE_DIAG only\n",
        "    detail::StaticVertexCacheKey diagKey; // P3FES_CACHE_DIAG only\n"
        "    detail::StaticVertexCacheKey reuseKey; // [p3-cache]\n")
replace("    unsigned long long verts = 0u, draws = 0u, uploads = 0u;\n",
        "    unsigned long long verts = 0u, draws = 0u, uploads = 0u;\n"
        "    unsigned long long reused = 0u, redone = 0u, skinned = 0u;\n")
replace("        g_split = {};\n",
        "        std::fprintf(stderr, \"[vertex-cache] reused=%llu static-redone=%llu animated=%llu\\n\",\n"
        "                     g_split.reused, g_split.redone, g_split.skinned);\n"
        "        g_split = {};\n")

start_mark = "                #pragma omp parallel for schedule(static) if (part.sourceVertices.size() > 256u) // [p3-threads]\n"
end_mark = "                diffuse.color = WHITE;\n            }\n            else\n"
start = s.find(start_mark)
end = s.find(end_mark)
if start < 0 or end < start or s.count(end_mark) != 1:
    raise SystemExit("unexpected source, nothing changed: vertex loop")
head = """                // [p3-cache] unmoved, unchanged parts keep the vertex data already on the GPU.
                static const bool cacheOn = [] { const char *v = std::getenv("P3_VERTEX_CACHE"); return !v || *v != '0'; }();
                const bool dualOn = part.materialIndex < state.materialDualPasses.size() &&
                                    state.materialDualPasses[part.materialIndex].enabled;
                const bool envOn = part.materialIndex < state.materialEnvPasses.size() &&
                                   state.materialEnvPasses[part.materialIndex].enabled;
                const MeshDrawState::UvTransform noUv{};
                const auto &uvNow = uvTransform ? *uvTransform : noUv;
                // The extra passes overwrite the same buffers, so those parts are never reused.
                const bool cacheable = cacheOn && !part.skinned && !dualOn && !envOn;
                const bool reuse = cacheable && part.reuseKey.matches(model, part.material, color, part.lighting,
                                                                      part.hasPrelight, state, uvNow);
                if (reuse)
                    g_split.reused += part.sourceVertices.size();
                else
                {
                (part.skinned ? g_split.skinned : g_split.redone) += part.sourceVertices.size();
                if (cacheable)
                    part.reuseKey.capture(model, part.material, color, part.lighting, part.hasPrelight, state, uvNow);
                else
                    part.reuseKey.invalidate();
"""
s = s[:start] + head + s[start:end] + "                }\n" + s[end:]
open(p, "w").write(s)
print("patched")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/cache.py /work/src
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
