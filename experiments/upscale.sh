#!/usr/bin/env bash
# Stretches the smaller picture over the whole screen. Run after render_scale.sh.
#   bash upscale.sh         apply
#   bash upscale.sh undo    remove
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/upscale.py" >/dev/null <<'PY'
import os, shutil, sys
p = sys.argv[1] + "/p3fes/native_renderer/renderer_raylib.cpp"
bak = p + ".before-upscale"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("full-screen stretch removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-upscale]" in s:
    print("already applied")
    raise SystemExit(0)
if "[p3-scale]" not in s:
    raise SystemExit("run render_scale.sh first, nothing changed")

def replace(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip())
    s = s.replace(old, new)

helpers = """// [p3-upscale] Draw into a smaller off-screen picture, then stretch it over the whole screen.
static RenderTexture2D g_p3Screen = {};
static bool g_p3InFrame = false;

inline void p3BindScreen()
{
    glBindFramebuffer(GL_FRAMEBUFFER, g_p3InFrame ? g_p3Screen.id : 0u);
}

inline void p3BeginScreen()
{
    if (p3Scale() >= 1.0f)
        return;
    if (g_p3Screen.id == 0u)
    {
        g_p3Screen = LoadRenderTexture(p3RenderWidth(), p3RenderHeight());
        std::fprintf(stderr, "[p3-upscale] off-screen picture %dx%d id=%u\\n", p3RenderWidth(), p3RenderHeight(), g_p3Screen.id);
    }
    g_p3InFrame = true;
    p3BindScreen();
}

inline void p3PresentScreen()
{
    if (!g_p3InFrame)
        return;
    rlDrawRenderBatchActive();
    glDisable(GL_SCISSOR_TEST);
    glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);
#if defined(GRAPHICS_API_OPENGL_ES2)
    const GLenum unused = GL_DEPTH_ATTACHMENT; // depth is not needed any more
    glInvalidateFramebuffer(GL_FRAMEBUFFER, 1, &unused);
#endif
    g_p3InFrame = false;
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, g_p3Screen.id);
    glBlitFramebuffer(0, 0, g_p3Screen.texture.width, g_p3Screen.texture.height,
                      0, 0, GetRenderWidth(), GetRenderHeight(), GL_COLOR_BUFFER_BIT, GL_LINEAR);
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
}

"""

replace("        BeginDrawing();\n", "        BeginDrawing();\n        p3BeginScreen();\n")
replace("        EndDrawing();\n", "        p3PresentScreen();\n        EndDrawing();\n")
replace("rlDisableFramebuffer();\n", "rlDisableFramebuffer();\n        p3BindScreen();\n")
replace("glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);", "glBindFramebuffer(GL_READ_FRAMEBUFFER, g_p3Screen.id);")
replace("        glBindFramebuffer(GL_FRAMEBUFFER, 0);\n        return true;\n",
        "        p3BindScreen();\n        return true;\n")
# added last: the helpers contain GetRenderWidth() and framebuffer calls of their own
replace("struct FitViewport\n{", helpers + "struct FitViewport\n{")
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("full-screen stretch added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/upscale.py /work/src $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$MODE" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
