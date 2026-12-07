#!/usr/bin/env bash
# Faster skinning and lighting maths. Needs models.sh.
#   bash fastvertex.sh         apply
#   bash fastvertex.sh undo    remove
# Turn off without rebuilding: export P3_FAST_VERTEX=0 in the launcher.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/fastvertex.py" >/dev/null <<'PY'
HEADER = r"""// [p3-fastvertex] Skinning and lighting four numbers at a time (GCC vector types, NEON on ARM).
// Same results as poseSkinVertex() / shadeVertexColor(), to within rounding.
#pragma once

#include "renderer.h"

#include <cmath>
#include <cstring>

namespace p3fes::native_renderer
{
typedef float p3v4 __attribute__((vector_size(16)));
typedef int p3i4 __attribute__((vector_size(16)));

inline p3v4 p3Load4(const float *p)
{
    p3v4 v;
    std::memcpy(&v, p, sizeof(v));
    return v;
}

inline void p3Pose(const Vertex &source, const std::vector<Matrix4> &palette, Vertex &out)
{
    out.texCoord = source.texCoord;
    p3v4 position = {0.0f, 0.0f, 0.0f, 0.0f};
    p3v4 normal = {0.0f, 0.0f, 0.0f, 0.0f};
    float weightSum = 0.0f;
    const std::size_t bones = palette.size();
    for (std::size_t i = 0; i < source.weights.size(); ++i)
    {
        const float weight = source.weights[i];
        const std::size_t bone = source.bones[i];
        if (!(weight > 0.0f) || !std::isfinite(weight) || bone >= bones)
            continue;
        const float *m = palette[bone].data();
        const p3v4 c0 = p3Load4(m), c1 = p3Load4(m + 4), c2 = p3Load4(m + 8), c3 = p3Load4(m + 12);
        position += (c0 * source.position[0] + c1 * source.position[1] + c2 * source.position[2] + c3) * weight;
        normal += (c0 * source.normal[0] + c1 * source.normal[1] + c2 * source.normal[2]) * weight;
        weightSum += weight;
    }
    if (!(weightSum > 1.0e-8f))
    {
        out.position = source.position;
        out.normal = source.normal;
        return;
    }
    position *= 1.0f / weightSum;
    out.position = {position[0], position[1], position[2]};
    const float length = std::sqrt(normal[0] * normal[0] + normal[1] * normal[1] + normal[2] * normal[2]);
    if (length > 1.0e-8f)
    {
        normal *= 1.0f / length;
        out.normal = {normal[0], normal[1], normal[2]};
    }
    else
        out.normal = source.normal;
}

// Everything that is the same for all vertices of one part, worked out once.
struct P3Light
{
    static constexpr int kMax = 8;
    bool lit = false, prelight = false, fallback = false;
    int count = 0;
    p3v4 ambient{}, tint{}, model0{}, model1{}, model2{};
    p3v4 color[kMax]{};
    float direction[kMax][3]{};
    unsigned alpha = 255u;
};

inline P3Light p3PrepareLight(const Material &material, const std::array<std::uint8_t, 4> &materialColor,
                              bool meshLighting, bool hasPrelight, const MeshDrawState &state, const Matrix4 &model)
{
    P3Light out;
    out.lit = meshLighting && state.lightingEnabled;
    out.prelight = hasPrelight;
    out.tint = p3v4{materialColor[0] / 255.0f, materialColor[1] / 255.0f, materialColor[2] / 255.0f, 0.0f};
    out.alpha = materialColor[3];
    if (!out.lit)
        return out;
    // point and spot lights keep using the original code
    if (!state.localLights.empty() || state.directionalLights.size() > static_cast<std::size_t>(P3Light::kMax))
    {
        out.fallback = true;
        return out;
    }
    out.ambient = p3v4{state.ambientLight[0] * material.ambient, state.ambientLight[1] * material.ambient,
                       state.ambientLight[2] * material.ambient, 0.0f};
    out.model0 = p3v4{model[0], model[1], model[2], 0.0f};
    out.model1 = p3v4{model[4], model[5], model[6], 0.0f};
    out.model2 = p3v4{model[8], model[9], model[10], 0.0f};
    for (const auto &light : state.directionalLights)
    {
        out.color[out.count] = p3v4{light.color[0] * material.diffuse, light.color[1] * material.diffuse,
                                    light.color[2] * material.diffuse, 0.0f};
        for (int c = 0; c < 3; ++c)
            out.direction[out.count][c] = light.direction[c];
        ++out.count;
    }
    return out;
}

inline void p3Shade(const Vertex &vertex, const P3Light &light, unsigned char *out)
{
    const p3v4 vertexColor = p3v4{float(vertex.color[0]), float(vertex.color[1]), float(vertex.color[2]), 0.0f} * (1.0f / 255.0f);
    p3v4 rgb = vertexColor;
    if (light.lit)
    {
        rgb = light.prelight ? vertexColor + light.ambient : light.ambient;
        p3v4 n = light.model0 * vertex.normal[0] + light.model1 * vertex.normal[1] + light.model2 * vertex.normal[2];
        const float length = std::sqrt(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]);
        if (length > 1.0e-8f)
            n *= 1.0f / length;
        for (int i = 0; i < light.count; ++i)
        {
            const float diffuse = -(n[0] * light.direction[i][0] + n[1] * light.direction[i][1] + n[2] * light.direction[i][2]);
            if (diffuse > 0.0f)
                rgb += light.color[i] * diffuse;
        }
    }
    const p3v4 zero = {0.0f, 0.0f, 0.0f, 0.0f};
    const p3v4 one = {1.0f, 1.0f, 1.0f, 1.0f};
    rgb = rgb > zero ? rgb : zero;
    rgb = rgb < one ? rgb : one;
    rgb *= light.tint;
    rgb = rgb < one ? rgb : one;
    const p3i4 bytes = __builtin_convertvector(rgb * 255.0f + 0.5f, p3i4);
    out[0] = static_cast<unsigned char>(bytes[0]);
    out[1] = static_cast<unsigned char>(bytes[1]);
    out[2] = static_cast<unsigned char>(bytes[2]);
    out[3] = static_cast<unsigned char>((static_cast<unsigned>(vertex.color[3]) * light.alpha + 127u) / 255u);
}
} // namespace p3fes::native_renderer
"""
import os, shutil, sys
base = sys.argv[1] + "/p3fes/native_renderer/"
p = base + "renderer_raylib.cpp"
bak = p + ".before-fastvertex"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("fast vertex maths removed")
    raise SystemExit(0)
s = open(p).read()
if "p3_fast_vertex.h" in s:
    print("already applied")
    raise SystemExit(0)

def replace(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip())
    s = s.replace(old, new)

replace('#include "screen_batch.h"\n', '#include "screen_batch.h"\n#include "p3_fast_vertex.h"\n')
replace("                const double p3CpuStart = GetTime();\n",
        "                static const bool p3Fast = [] { const char *v = std::getenv(\"P3_FAST_VERTEX\"); return !v || *v != '0'; }();\n"
        "                const P3Light p3Light = p3PrepareLight(part.material, color, part.lighting, part.hasPrelight, state, model);\n"
        "                const double p3CpuStart = GetTime();\n")
replace("                    posed = part.skinned ? poseSkinVertex(part.sourceVertices[i], state.skinPalette) : part.sourceVertices[i];\n",
        "                    if (p3Fast && part.skinned)\n"
        "                        p3Pose(part.sourceVertices[i], state.skinPalette, posed);\n"
        "                    else\n"
        "                        posed = part.skinned ? poseSkinVertex(part.sourceVertices[i], state.skinPalette) : part.sourceVertices[i];\n")
replace("                    const auto shaded = shadeVertexColor(posed, part.material, color,\n"
        "                                                         part.lighting, part.hasPrelight, state, model);\n"
        "                    std::memcpy(part.shadedColors.data() + i * 4u, shaded.data(), 4u);\n",
        "                    if (p3Fast && !p3Light.fallback)\n"
        "                        p3Shade(posed, p3Light, part.shadedColors.data() + i * 4u);\n"
        "                    else\n"
        "                    {\n"
        "                        const auto shaded = shadeVertexColor(posed, part.material, color,\n"
        "                                                             part.lighting, part.hasPrelight, state, model);\n"
        "                        std::memcpy(part.shadedColors.data() + i * 4u, shaded.data(), 4u);\n"
        "                    }\n")
# the model shaders do not read normals, so uploading them every frame is wasted time
replace("                    splitUpload(part.mesh, 2, part.mesh.normals,\n",
        "                    if (!p3Fast)\n                    splitUpload(part.mesh, 2, part.mesh.normals,\n")
shutil.copyfile(p, bak)
open(base + "p3_fast_vertex.h", "w").write(HEADER)
open(p, "w").write(s)
print("fast vertex maths added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/fastvertex.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
