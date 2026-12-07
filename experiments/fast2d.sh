#!/usr/bin/env bash
# Faster streaming for 2D drawing, plus [2d-split] timers.
#   bash fast2d.sh         apply
#   bash fast2d.sh undo    remove
# Turn off without rebuilding: export P3_FAST2D=0 in the launcher.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/fast2d.py" >/dev/null <<'PY'
import os, shutil, sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
bak = p + ".before-fast2d"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("fast 2D removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-fast2d]" in s:
    print("already applied")
    raise SystemExit(0)

def replace(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip())
    s = s.replace(old, new)

helpers = r"""// [p3-fast2d] Stream 2D vertices into one large buffer, appending without waiting for the GPU.
// P3_FAST2D=0 goes back to the old path.
struct P3Stats2D
{
    double total = 0.0, draw = 0.0, last = 0.0;
    unsigned long long calls = 0u, draws = 0u, verts = 0u;
} g_2d;

inline bool p3Fast2DEnabled()
{
    static const bool on = [] { const char *v = std::getenv("P3_FAST2D"); return !v || *v != '0'; }();
    return on;
}

struct P3Timer2D
{
    double start = GetTime();
    ~P3Timer2D()
    {
        const double now = GetTime();
        g_2d.total += now - start;
        ++g_2d.calls;
        if (now - g_2d.last >= 5.0)
        {
            std::fprintf(stderr, "[2d-split] in %.1fs: total=%.0fms draw=%.0fms calls=%llu draws=%llu verts=%llu fast=%d\n",
                         now - g_2d.last, g_2d.total * 1000.0, g_2d.draw * 1000.0, g_2d.calls, g_2d.draws,
                         g_2d.verts, p3Fast2DEnabled() ? 1 : 0);
            g_2d = {};
            g_2d.last = now;
        }
    }
};

struct P3DrawTimer2D
{
    double start = GetTime();
    explicit P3DrawTimer2D(std::size_t verts) { ++g_2d.draws; g_2d.verts += verts; }
    ~P3DrawTimer2D() { g_2d.draw += GetTime() - start; }
};

inline bool p3Draw2D(int primitive, const std::vector<ScreenVertex> &vertices, unsigned int textureId, const Shader *shader)
{
    if (!p3Fast2DEnabled() || (primitive != RL_TRIANGLES && primitive != RL_LINES))
        return false;
    constexpr std::size_t kCapacity = 128u * 1024u; // vertices
    constexpr GLsizei kStride = static_cast<GLsizei>(sizeof(ScreenVertex));
    static GLuint vao = 0u, vbo = 0u;
    static std::size_t used = 0u;
    const std::size_t count = vertices.size();
    if (count > kCapacity)
        return false;
    if (vao == 0u)
    {
        glGenVertexArrays(1, &vao);
        glGenBuffers(1, &vbo);
        glBindVertexArray(vao);
        glBindBuffer(GL_ARRAY_BUFFER, vbo);
        glBufferData(GL_ARRAY_BUFFER, kCapacity * sizeof(ScreenVertex), nullptr, GL_STREAM_DRAW);
        glEnableVertexAttribArray(0); // vertexPosition
        glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, kStride, reinterpret_cast<const void *>(offsetof(ScreenVertex, x)));
        glEnableVertexAttribArray(1); // vertexTexCoord
        glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, kStride, reinterpret_cast<const void *>(offsetof(ScreenVertex, u)));
        glEnableVertexAttribArray(3); // vertexColor
        glVertexAttribPointer(3, 4, GL_UNSIGNED_BYTE, GL_TRUE, kStride, reinterpret_cast<const void *>(offsetof(ScreenVertex, color)));
    }
    glBindVertexArray(vao);
    glBindBuffer(GL_ARRAY_BUFFER, vbo);
    if (used + count > kCapacity)
    {
        glBufferData(GL_ARRAY_BUFFER, kCapacity * sizeof(ScreenVertex), nullptr, GL_STREAM_DRAW); // fresh storage
        used = 0u;
    }
    void *target = glMapBufferRange(GL_ARRAY_BUFFER, used * sizeof(ScreenVertex), count * sizeof(ScreenVertex),
                                    GL_MAP_WRITE_BIT | GL_MAP_UNSYNCHRONIZED_BIT | GL_MAP_INVALIDATE_RANGE_BIT);
    if (!target)
    {
        glBindVertexArray(0);
        glBindBuffer(GL_ARRAY_BUFFER, 0);
        return false;
    }
    std::memcpy(target, vertices.data(), count * sizeof(ScreenVertex));
    glUnmapBuffer(GL_ARRAY_BUFFER);

    const unsigned int program = shader ? shader->id : rlGetShaderIdDefault();
    const int *locs = shader ? shader->locs : rlGetShaderLocsDefault();
    glUseProgram(program);
    const Matrix mvp = MatrixMultiply(rlGetMatrixModelview(), rlGetMatrixProjection());
    glUniformMatrix4fv(locs[SHADER_LOC_MATRIX_MVP], 1, GL_FALSE, MatrixToFloat(mvp));
    if (locs[SHADER_LOC_COLOR_DIFFUSE] >= 0)
        glUniform4f(locs[SHADER_LOC_COLOR_DIFFUSE], 1.0f, 1.0f, 1.0f, 1.0f);
    if (locs[SHADER_LOC_MAP_DIFFUSE] >= 0)
        glUniform1i(locs[SHADER_LOC_MAP_DIFFUSE], 0);
    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, textureId ? textureId : rlGetTextureIdDefault());
    glDrawArrays(primitive == RL_LINES ? GL_LINES : GL_TRIANGLES, static_cast<GLint>(used), static_cast<GLsizei>(count));
    used += count;
    glBindTexture(GL_TEXTURE_2D, 0);
    glBindVertexArray(0);
    glBindBuffer(GL_ARRAY_BUFFER, 0);
    glUseProgram(0);
    return true;
}

"""

replace("        if (vertices.empty() || sourceWidth <= 0.0f || sourceHeight <= 0.0f)\n            return;\n        if (m_in3D)\n",
        "        if (vertices.empty() || sourceWidth <= 0.0f || sourceHeight <= 0.0f)\n            return;\n"
        "        P3Timer2D p3Total;\n        if (m_in3D)\n")
replace("        const auto drawVertices = [&]\n        {\n            rlBegin(primitive);\n",
        "        const auto drawVertices = [&]\n        {\n"
        "            P3DrawTimer2D p3Draw(vertices.size());\n"
        "            if (p3Draw2D(primitive, vertices, textureId, stateShader ? &m_stateShader : nullptr))\n"
        "                return;\n"
        "            rlBegin(primitive);\n")
replace("struct FitViewport\n{", helpers + "struct FitViewport\n{")
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("fast 2D added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/fast2d.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
