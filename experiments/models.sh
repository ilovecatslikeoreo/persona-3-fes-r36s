#!/usr/bin/env bash
# Model drawing: faster maths, a timer, and an optional single pass.
#   bash models.sh         apply
#   bash models.sh undo    remove
# Single pass is off unless the launcher has: export P3_ONE_PASS=1
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/models.py" >/dev/null <<'PY'
import os, shutil, sys
base = sys.argv[1] + "/p3fes/native_renderer/"
names = ["renderer_raylib.cpp", "lighting.h"]
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    for n in names:
        if not os.path.exists(base + n + ".before-models"):
            raise SystemExit("nothing to undo")
    for n in names:
        shutil.copyfile(base + n + ".before-models", base + n)
        os.utime(base + n)
    print("model changes removed")
    raise SystemExit(0)
text = {n: open(base + n).read() for n in names}
if "[p3-models]" in text["renderer_raylib.cpp"]:
    print("already applied")
    raise SystemExit(0)

def replace(name, old, new):
    if text[name].count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip())
    text[name] = text[name].replace(old, new)

r = "renderer_raylib.cpp"
# 1. optional single pass for static parts
replace(r, "struct MeshSplit\n{",
        "// [p3-models] P3_ONE_PASS=1 draws FB_ONLY alpha-tested static parts once, like skinned parts.\n"
        "inline bool p3OnePass()\n{\n"
        "    static const bool on = [] { const char *v = std::getenv(\"P3_ONE_PASS\"); return v && *v == '1'; }();\n"
        "    return on;\n}\n\n"
        "struct MeshSplit\n{")
replace(r, "alphaTestFbOnly(state.alphaTest) && !part.skinned &&",
        "!p3OnePass() && alphaTestFbOnly(state.alphaTest) && !part.skinned &&")
# 2. time the processor-side vertex loop
replace(r, "    unsigned long long reused = 0u, redone = 0u, skinned = 0u;\n",
        "    unsigned long long reused = 0u, redone = 0u, skinned = 0u;\n    double cpu = 0.0;\n")
replace(r, "        g_split = {};\n",
        "        std::fprintf(stderr, \"[vertex-cpu] loop=%.0fms onepass=%d\\n\", g_split.cpu * 1000.0, p3OnePass() ? 1 : 0);\n"
        "        g_split = {};\n")
loop = ("                #pragma omp parallel for schedule(static) if (part.sourceVertices.size() > 256u) // [p3-threads]\n"
        "                for (std::size_t i = 0; i < part.sourceVertices.size(); ++i)\n"
        "                {\n"
        "                    Vertex &posed = part.posedVertices[i];\n")
replace(r, loop, "                const double p3CpuStart = GetTime();\n" + loop)
upload = "                if (part.skinned)\n                {\n                    splitUpload(part.mesh, 0, part.mesh.vertices,"
replace(r, upload, "                g_split.cpu += GetTime() - p3CpuStart;\n" + upload)
# 3. safe maths speed-ups (same results)
replace(r, "#include \"renderer.h\"\n",
        "#pragma GCC optimize(\"no-math-errno\", \"no-trapping-math\")\n#include \"renderer.h\"\n")
replace("lighting.h", "std::lround(std::clamp(value, 0.0f, 1.0f) * 255.0f)", "std::clamp(value, 0.0f, 1.0f) * 255.0f + 0.5f")

for n in names:
    shutil.copyfile(base + n, base + n + ".before-models")
    open(base + n, "w").write(text[n])
print("model changes added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/models.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
