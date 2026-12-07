#!/usr/bin/env bash
# Streams changing model data through a ring buffer. Needs fastdraw.sh (apply drawsplit.sh before or after).
#   bash stream.sh         apply
#   bash stream.sh undo    remove
# Turn off without rebuilding: export P3_STREAM=0 in the launcher.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/stream.py" >/dev/null <<'PY'
import os, shutil, sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
bak = p + ".before-stream"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("model streaming removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-stream]" in s:
    print("already applied")
    raise SystemExit(0)
def rep(old, new, count=1):
    global s
    if s.count(old) != count:
        raise SystemExit("unexpected source, nothing changed: " + old.strip()[:70])
    s = s.replace(old, new)

helpers = r"""// [p3-stream] Changing model data (positions, texture coordinates, colours) goes into one large ring buffer
// that the graphics chip is never reading from, instead of overwriting each mesh's own buffers.
// The mesh's VAO is re-pointed at the new data just before it is drawn. P3_STREAM=0 disables.
struct P3StreamAttr
{
    const void *src = nullptr;
    int size = 0;
    unsigned int offset = 0u, gen = 0u;
    bool active = false, fresh = false;
};
struct P3StreamMesh { P3StreamAttr a[4]; };
static std::unordered_map<unsigned int, P3StreamMesh> g_p3Streams;
static GLuint g_p3Ring = 0u;
static std::size_t g_p3Head = 0u;
static unsigned int g_p3Gen = 1u;
static std::vector<char> g_p3Staging;
constexpr std::size_t kP3Ring = 16u * 1024u * 1024u;

inline bool p3StreamOn()
{
    static const bool on = [] { const char *v = std::getenv("P3_STREAM"); return !v || *v != '0'; }();
    return on;
}
inline void p3StreamForget(unsigned int vao) { g_p3Streams.erase(vao); }

inline bool p3StreamUpload(::Mesh mesh, int index, const void *data, int size, int offset)
{
    if (!p3StreamOn() || offset != 0 || (index != 0 && index != 1 && index != 3) || mesh.vaoId == 0u || size <= 0 || data == nullptr)
        return false;
    P3StreamAttr &e = g_p3Streams[mesh.vaoId].a[index];
    e.src = data;
    e.size = size;
    e.active = true;
    e.fresh = true;
    return true;
}

inline std::size_t p3Align16(std::size_t n) { return (n + 15u) & ~static_cast<std::size_t>(15u); }

inline void p3StreamRefresh(::Mesh mesh)
{
    if (g_p3Streams.empty())
        return;
    const auto it = g_p3Streams.find(mesh.vaoId);
    if (it == g_p3Streams.end())
        return;
    P3StreamMesh &sm = it->second;
    static const int kAttrs[3] = {0, 1, 3};
    std::size_t need = 0u;
    for (int i : kAttrs)
        if (sm.a[i].active && (sm.a[i].fresh || sm.a[i].gen != g_p3Gen))
            need += p3Align16(static_cast<std::size_t>(sm.a[i].size));
    if (need == 0u)
        return;
    if (g_p3Ring == 0u)
    {
        glGenBuffers(1, &g_p3Ring);
        glBindBuffer(GL_ARRAY_BUFFER, g_p3Ring);
        glBufferData(GL_ARRAY_BUFFER, kP3Ring, nullptr, GL_STREAM_DRAW);
    }
    glBindBuffer(GL_ARRAY_BUFFER, g_p3Ring);
    if (g_p3Head + need > kP3Ring)
    {
        glBufferData(GL_ARRAY_BUFFER, kP3Ring, nullptr, GL_STREAM_DRAW); // fresh storage: old data stays valid for the chip
        g_p3Head = 0u;
        ++g_p3Gen;
        need = 0u;
        for (int i : kAttrs)
            if (sm.a[i].active)
                need += p3Align16(static_cast<std::size_t>(sm.a[i].size));
    }
    void *mapped = glMapBufferRange(GL_ARRAY_BUFFER, static_cast<GLintptr>(g_p3Head), static_cast<GLsizeiptr>(need),
                                    GL_MAP_WRITE_BIT | GL_MAP_UNSYNCHRONIZED_BIT | GL_MAP_INVALIDATE_RANGE_BIT);
    char *dst = static_cast<char *>(mapped);
    if (!dst)
    {
        g_p3Staging.resize(need);
        dst = g_p3Staging.data();
    }
    glBindVertexArray(mesh.vaoId);
    std::size_t at = 0u;
    for (int i : kAttrs)
    {
        P3StreamAttr &a = sm.a[i];
        if (!a.active || !(a.fresh || a.gen != g_p3Gen))
            continue;
        std::memcpy(dst + at, a.src, static_cast<std::size_t>(a.size));
        a.offset = static_cast<unsigned int>(g_p3Head + at);
        a.gen = g_p3Gen;
        a.fresh = false;
        at += p3Align16(static_cast<std::size_t>(a.size));
    }
    if (mapped)
        glUnmapBuffer(GL_ARRAY_BUFFER);
    else
        glBufferSubData(GL_ARRAY_BUFFER, static_cast<GLintptr>(g_p3Head), static_cast<GLsizeiptr>(need), dst);
    for (int i : kAttrs)
    {
        const P3StreamAttr &a = sm.a[i];
        if (!a.active || a.offset < g_p3Head || a.offset >= g_p3Head + need)
            continue;
        const void *where = reinterpret_cast<const void *>(static_cast<std::uintptr_t>(a.offset));
        if (i == 0) glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, 0, where);
        else if (i == 1) glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, 0, where);
        else glVertexAttribPointer(3, 4, GL_UNSIGNED_BYTE, GL_TRUE, 0, where);
    }
    glBindVertexArray(0);
    glBindBuffer(GL_ARRAY_BUFFER, 0);
    g_p3Head += at;
}

"""
rep("inline void splitUpload(::Mesh mesh, int index, const void *data, int size, int offset)", helpers + "inline void splitUpload(::Mesh mesh, int index, const void *data, int size, int offset)")
rep("    UpdateMeshBuffer(mesh, index, data, size, offset);\n",
    "    if (!p3StreamUpload(mesh, index, data, size, offset))\n        UpdateMeshBuffer(mesh, index, data, size, offset);\n")
rep("    p3DrawMesh(mesh, material, transform);\n", "    p3StreamRefresh(mesh);\n    p3DrawMesh(mesh, material, transform);\n")
rep("UnloadMesh(part.mesh);", "(p3StreamForget(part.mesh.vaoId), UnloadMesh(part.mesh));", 3)
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("model streaming added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/stream.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
