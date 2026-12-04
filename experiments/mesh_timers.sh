#!/usr/bin/env bash
# Undoes speed_test.sh and adds timers that split up the mesh drawing time.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/arm" ] && [ -f "$ROOT/work/speed.py" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/split.py" >/dev/null <<'PY'
p = "/work/src/p3fes/native_renderer/renderer_raylib.cpp"
s = open(p).read()
if "[mesh-split]" in s:
    print("timers already present")
else:
    anchor = "constexpr std::size_t kMaterialMapCount"
    if s.count(anchor) != 1 or "UpdateMeshBuffer(" not in s or "DrawMesh(" not in s:
        raise SystemExit("unexpected source, nothing changed")
    helpers = """struct MeshSplit
{
    double upload = 0.0, draw = 0.0;
    unsigned long long verts = 0u, draws = 0u, uploads = 0u;
    double last = 0.0;
} g_split;

inline void splitUpload(::Mesh mesh, int index, const void *data, int size, int offset)
{
    const double start = GetTime();
    UpdateMeshBuffer(mesh, index, data, size, offset);
    g_split.upload += GetTime() - start;
    ++g_split.uploads;
}

inline void splitDraw(::Mesh mesh, ::Material material, ::Matrix transform)
{
    const double start = GetTime();
    DrawMesh(mesh, material, transform);
    const double now = GetTime();
    g_split.draw += now - start;
    g_split.verts += static_cast<unsigned long long>(mesh.vertexCount);
    ++g_split.draws;
    if (now - g_split.last >= 5.0)
    {
        std::fprintf(stderr, "[mesh-split] in %.1fs: upload=%.0fms(%llu) draw=%.0fms(%llu) verts=%llu\\n",
                     now - g_split.last, g_split.upload * 1000.0, g_split.uploads, g_split.draw * 1000.0,
                     g_split.draws, g_split.verts);
        g_split = {};
        g_split.last = now;
    }
}

"""
    s = s.replace("UpdateMeshBuffer(", "splitUpload(").replace("DrawMesh(", "splitDraw(")
    s = s.replace(anchor, helpers + anchor)
    open(p, "w").write(s)
    print("timers added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/speed.py undo
        python3 -I /work/split.py
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
