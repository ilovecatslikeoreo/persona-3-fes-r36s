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
import os, shutil, sys
p = sys.argv[1] + "/_deps/raylib-src/src/platforms/rcore_drm.c"
bak = p + ".before-pageflip"
if len(sys.argv) > 2 and sys.argv[2] == "undo":
    if not os.path.exists(bak):
        raise SystemExit("nothing to undo")
    shutil.copyfile(bak, p)
    print("page flip removed")
    raise SystemExit(0)
s = open(p).read()
if "[p3-pageflip]" in s:
    print("already applied")
    raise SystemExit(0)

start = s.find("\nvoid SwapScreenBuffer(void)\n{")
end = s.find("\n}\n", start + 1)
if start < 0 or end < 0:
    raise SystemExit("function not found, nothing changed")
body = s[start:end + 3]
for mark in ("DrmFramebufferData", "DestroyDrmFramebuffer", "[swap-split]"):
    if mark not in body:
        raise SystemExit("unexpected function, nothing changed: no " + mark)

new = r"""
// [p3-pageflip] Queue each new frame with a page flip instead of a full mode set.
#include <poll.h>
static struct gbm_bo *p3OldBO = NULL;   // on screen until the queued flip completes
static int p3FlipPending = 0;
static int p3FlipEnabled = -1;

static void P3FlipDone(int fd, unsigned int frame, unsigned int sec, unsigned int usec, void *data)
{
    (void)fd; (void)frame; (void)sec; (void)usec; (void)data;
    p3FlipPending = 0;
}

static void P3WaitForFlip(void)
{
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
    if (p3OldBO) gbm_surface_release_buffer(platform.gbmSurface, p3OldBO);
    p3OldBO = NULL;
}

void SwapScreenBuffer(void)
{
    static double waitSum = 0.0, eglSum = 0.0, showSum = 0.0; // [swap-split]
    static int swaps = 0;

    if (p3FlipEnabled < 0)
    {
        const char *value = getenv("P3_PAGEFLIP");
        p3FlipEnabled = (value == NULL || value[0] != '0');
    }

    const double w0 = GetTime();
    P3WaitForFlip();
    const double t0 = GetTime();
    eglSwapBuffers(platform.device, platform.surface);
    const double t1 = GetTime();

    if (!platform.gbmSurface || (platform.fd == -1) || !platform.connector || !platform.crtc)
    {
        TRACELOG(LOG_ERROR, "DISPLAY: DRM initialization failed to swap");
        return;
    }

    struct gbm_bo *bo = gbm_surface_lock_front_buffer(platform.gbmSurface);
    if (!bo)
    {
        TRACELOG(LOG_ERROR, "DISPLAY: Failed GBM to lock front buffer");
        return;
    }

    DrmFramebufferData *framebufferData = gbm_bo_get_user_data(bo);
    if (!framebufferData)
    {
        framebufferData = malloc(sizeof(*framebufferData));
        if (!framebufferData)
        {
            TRACELOG(LOG_ERROR, "DISPLAY: Failed to allocate framebuffer cache");
            gbm_surface_release_buffer(platform.gbmSurface, bo);
            return;
        }
        framebufferData->fd = platform.fd;
        framebufferData->fb = 0;
        int added = drmModeAddFB(platform.fd,
            platform.connector->modes[platform.modeIndex].hdisplay,
            platform.connector->modes[platform.modeIndex].vdisplay,
            24, 32, gbm_bo_get_stride(bo), gbm_bo_get_handle(bo).u32, &framebufferData->fb);
        if (added != 0)
        {
            TRACELOG(LOG_ERROR, "DISPLAY: drmModeAddFB() failed with result: %d", added);
            free(framebufferData);
            gbm_surface_release_buffer(platform.gbmSurface, bo);
            return;
        }
        gbm_bo_set_user_data(bo, framebufferData, DestroyDrmFramebuffer);
    }

    const double t2 = GetTime();
    int flipped = 0;
    if (p3FlipEnabled && platform.prevBO)
    {
        int result = drmModePageFlip(platform.fd, platform.crtc->crtc_id, framebufferData->fb,
                                     DRM_MODE_PAGE_FLIP_EVENT, NULL);
        if (result == 0) flipped = 1;
        else
        {
            fprintf(stderr, "[p3-pageflip] flip refused (%d), going back to the old method\n", result);
            p3FlipEnabled = 0;
        }
    }
    if (!flipped)
    {
        int result = drmModeSetCrtc(platform.fd, platform.crtc->crtc_id, framebufferData->fb, 0, 0,
            &platform.connector->connector_id, 1, &platform.connector->modes[platform.modeIndex]);
        if (result != 0)
        {
            TRACELOG(LOG_ERROR, "DISPLAY: drmModeSetCrtc() failed with result: %d", result);
            gbm_surface_release_buffer(platform.gbmSurface, bo);
            return;
        }
    }

    waitSum += t0 - w0;
    eglSum += t1 - t0;
    showSum += GetTime() - t2;
    if (++swaps == 50)
    {
        fprintf(stderr, "[swap-split] per frame ms: flipwait=%.1f eglSwap=%.1f show=%.1f pageflip=%d\n",
                waitSum * 20.0, eglSum * 20.0, showSum * 20.0, p3FlipEnabled);
        waitSum = eglSum = showSum = 0.0;
        swaps = 0;
    }

    if (flipped)
    {
        p3OldBO = platform.prevBO;      // released after the flip has happened
        p3FlipPending = 1;
    }
    else if (platform.prevBO) gbm_surface_release_buffer(platform.gbmSurface, platform.prevBO);

    platform.prevBO = bo;
}
"""
shutil.copyfile(p, bak)
open(p, "w").write(s[:start] + new + s[end + 3:])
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
