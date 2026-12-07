#!/usr/bin/env bash
# Shows frames with a page flip instead of a full display mode set.
# Usage: bash page_flip.sh         (apply)
#        bash page_flip.sh undo    (revert)
# Without rebuilding, "export P3_PAGEFLIP=0" in the launcher also turns it off.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
MODE="${1:-apply}"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/pageflip.py" >/dev/null <<'PY'
import sys
p = sys.argv[1] + "/_deps/raylib-src/src/platforms/rcore_drm.c"
bak = p + ".before-pageflip"
import os, shutil
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    os.utime(p)
    print("page flip removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-pageflip]" in s:
    print("already applied")
    raise SystemExit(0)

def replace(old, new):
    global s
    if s.count(old) != 1:
        raise SystemExit("unexpected source, nothing changed: " + old.strip())
    s = s.replace(old, new)

replace("double GetTime(void);\nvoid SwapScreenBuffer(void)\n{\n",
r"""double GetTime(void);

// [p3-pageflip] Queue the new frame with a page flip instead of a full mode set per frame.
#include <poll.h>
static struct gbm_bo *p3OldBO = NULL;   // on screen until the queued flip completes
static uint32_t p3OldFB = 0;
static int p3FlipPending = 0;
static int p3FlipEnabled = -1;
static double p3WaitSum = 0.0;

static void P3FlipDone(int fd, unsigned int frame, unsigned int sec, unsigned int usec, void *data)
{
    (void)fd; (void)frame; (void)sec; (void)usec; (void)data;
    p3FlipPending = 0;
}

static void P3ReleaseOld(void)
{
    if (p3OldFB) drmModeRmFB(platform.fd, p3OldFB);
    if (p3OldBO) gbm_surface_release_buffer(platform.gbmSurface, p3OldBO);
    p3OldFB = 0;
    p3OldBO = NULL;
}

static void P3WaitForFlip(void)
{
    if (!p3FlipPending && !p3OldBO) return;
    const double start = GetTime();
    drmEventContext events = { 0 };
    events.version = 2;
    events.page_flip_handler = P3FlipDone;
    while (p3FlipPending)
    {
        struct pollfd wait = { platform.fd, POLLIN, 0 };
        if (poll(&wait, 1, 200) <= 0 || drmHandleEvent(platform.fd, &events) != 0)
        {
            fprintf(stderr, "[p3-pageflip] no flip event, going back to the old method\n");
            p3FlipEnabled = 0;
            p3FlipPending = 0;
        }
    }
    p3WaitSum += GetTime() - start;
    P3ReleaseOld();
}

void SwapScreenBuffer(void)
{
    if (p3FlipEnabled < 0)
    {
        const char *value = getenv("P3_PAGEFLIP");
        p3FlipEnabled = (value == NULL || value[0] != '0');
    }
    P3WaitForFlip();
""")

replace("    result = drmModeSetCrtc(platform.fd, platform.crtc->crtc_id, fb, 0, 0, &platform.connector->connector_id, 1, &platform.connector->modes[platform.modeIndex]);\n"
        '    if (result != 0) TRACELOG(LOG_ERROR, "DISPLAY: drmModeSetCrtc() failed with result: %d", result);\n',
"""    int flipped = 0;
    if (p3FlipEnabled && platform.prevBO)
    {
        result = drmModePageFlip(platform.fd, platform.crtc->crtc_id, fb, DRM_MODE_PAGE_FLIP_EVENT, NULL);
        if (result == 0) flipped = 1;
        else
        {
            fprintf(stderr, "[p3-pageflip] flip refused (%d), going back to the old method\\n", result);
            p3FlipEnabled = 0;
        }
    }
    if (!flipped)
    {
        result = drmModeSetCrtc(platform.fd, platform.crtc->crtc_id, fb, 0, 0, &platform.connector->connector_id, 1, &platform.connector->modes[platform.modeIndex]);
        if (result != 0) TRACELOG(LOG_ERROR, "DISPLAY: drmModeSetCrtc() failed with result: %d", result);
    }
""")

replace('        fprintf(stderr, "[swap-split] per frame ms: eglSwap=%.1f lock+addfb=%.1f setcrtc=%.1f\\n",\n'
        "                eglSum * 20.0, lockSum * 20.0, crtcSum * 20.0);\n",
        '        fprintf(stderr, "[swap-split] per frame ms: eglSwap=%.1f lock+addfb=%.1f show=%.1f flipwait=%.1f pageflip=%d\\n",\n'
        "                eglSum * 20.0, lockSum * 20.0, crtcSum * 20.0, p3WaitSum * 20.0, p3FlipEnabled);\n"
        "        p3WaitSum = 0.0;\n")

replace("    if (platform.prevFB)\n    {\n        result = drmModeRmFB",
"""    if (flipped)
    {
        // Keep the previous buffer until the flip has happened.
        p3OldBO = platform.prevBO;
        p3OldFB = platform.prevFB;
        p3FlipPending = 1;
        platform.prevBO = bo;
        platform.prevFB = fb;
        return;
    }

    if (platform.prevFB)
    {
        result = drmModeRmFB""")
shutil.copyfile(p, bak)
open(p, "w").write(s)
print("page flip added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/pageflip.py /work/arm $2
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" "$([ "$MODE" = undo ] && echo undo || echo apply)" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
