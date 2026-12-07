#!/usr/bin/env bash
# Leaner model draw call (same result, fewer GL calls). Needs ucache.sh.
#   bash fastdraw.sh         apply
#   bash fastdraw.sh undo    remove
# Turn off without rebuilding: export P3_FASTDRAW=0 in the launcher.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/fastdraw.py" >/dev/null <<'PY'
import os, shutil, sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
bak = p + ".before-fastdraw"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("lean mesh draw removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-fastdraw]" in s:
    print("already applied")
    raise SystemExit(0)
anchor = "inline void splitDraw(::Mesh mesh, ::Material material, ::Matrix transform)\n{\n    const double start = GetTime();\n    DrawMesh(mesh, material, transform);\n"
if s.count(anchor) != 1:
    raise SystemExit("unexpected source, nothing changed")
lean = r"""// [p3-fastdraw] Leaner DrawMesh: same maths and state, fewer GL calls. P3_FASTDRAW=0 uses raylib's DrawMesh.
inline void p3DrawMesh(::Mesh mesh, ::Material material, ::Matrix transform)
{
    static const bool on = [] { const char *v = std::getenv("P3_FASTDRAW"); return !v || *v != '0'; }();
    const int *locs = material.shader.locs;
    if (!on || mesh.vaoId == 0u || mesh.indices == nullptr || locs == nullptr || mesh.vboId == nullptr ||
        locs[SHADER_LOC_MATRIX_MVP] < 0 || locs[SHADER_LOC_COLOR_SPECULAR] != -1 || locs[SHADER_LOC_MATRIX_VIEW] != -1 ||
        locs[SHADER_LOC_MATRIX_PROJECTION] != -1 || locs[SHADER_LOC_MATRIX_MODEL] != -1 ||
        locs[SHADER_LOC_MATRIX_NORMAL] != -1 || rlIsStereoRenderEnabled())
    {
        DrawMesh(mesh, material, transform);
        return;
    }
    glUseProgram(material.shader.id);
    if (locs[SHADER_LOC_COLOR_DIFFUSE] != -1)
    {
        const auto &c = material.maps[MATERIAL_MAP_DIFFUSE].color;
        glUniform4f(locs[SHADER_LOC_COLOR_DIFFUSE], c.r / 255.0f, c.g / 255.0f, c.b / 255.0f, c.a / 255.0f);
    }
    const Matrix model = MatrixMultiply(transform, rlGetMatrixTransform());
    const Matrix mvp = MatrixMultiply(MatrixMultiply(model, rlGetMatrixModelview()), rlGetMatrixProjection());
    glUniformMatrix4fv(locs[SHADER_LOC_MATRIX_MVP], 1, GL_FALSE, MatrixToFloat(mvp));
    int lastSlot = 0;
    for (int i = 0; i < 12; ++i)
    {
        const unsigned int id = material.maps[i].texture.id;
        if (id == 0u)
            continue;
        if (i == MATERIAL_MAP_IRRADIANCE || i == MATERIAL_MAP_PREFILTER || i == MATERIAL_MAP_CUBEMAP)
        {
            DrawMesh(mesh, material, transform); // cube maps are never used here; stay safe
            return;
        }
        glActiveTexture(GL_TEXTURE0 + i);
        glBindTexture(GL_TEXTURE_2D, id);
        if (locs[SHADER_LOC_MAP_DIFFUSE + i] != -1)
            glUniform1i(locs[SHADER_LOC_MAP_DIFFUSE + i], i);
        lastSlot = i;
    }
    glBindVertexArray(mesh.vaoId);
    glDrawElements(GL_TRIANGLES, mesh.triangleCount * 3, GL_UNSIGNED_SHORT, nullptr);
    glBindVertexArray(0);
    for (int i = 0; i <= lastSlot; ++i)
    {
        if (material.maps[i].texture.id == 0u)
            continue;
        glActiveTexture(GL_TEXTURE0 + i);
        glBindTexture(GL_TEXTURE_2D, 0);
    }
    glActiveTexture(GL_TEXTURE0);
    glUseProgram(0);
}

"""
s = s.replace(anchor, lean + anchor.replace("    DrawMesh(mesh, material, transform);\n", "    p3DrawMesh(mesh, material, transform);\n"))
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("lean mesh draw added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/fastdraw.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
