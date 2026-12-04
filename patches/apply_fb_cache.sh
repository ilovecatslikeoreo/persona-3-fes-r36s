#!/usr/bin/env bash
set -euo pipefail

# Apply the GBM per-buffer DRM framebuffer cache patch to raylib's rcore_drm.c.
# Run from WSL. This script does NOT build or flash the game.

SOURCE="${1:-$HOME/p3fes-r36s/trixie/work/arm/_deps/raylib-src/src/platforms/rcore_drm.c}"
BACKUP="${SOURCE}.before_fb_cache_patch"

if [[ ! -f "$SOURCE" ]]; then
    echo "ERROR: Source file not found: $SOURCE"
    echo "Usage: $0 [/path/to/rcore_drm.c]"
    exit 1
fi

if grep -q 'DrmFramebufferData' "$SOURCE"; then
    echo "The framebuffer-cache patch already appears to be applied. No changes made."
    exit 0
fi

if [[ ! -e "$BACKUP" ]]; then
    echo "Creating backup: $BACKUP"
    sudo cp -a "$SOURCE" "$BACKUP"
else
    echo "Using existing backup: $BACKUP"
fi

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

python3 - "$SOURCE" "$TMP" <<'PY'
from pathlib import Path
import re
import sys

src = Path(sys.argv[1])
dst = Path(sys.argv[2])
s = src.read_text()

def replace_once(old, new, label):
    global s
    count = s.count(old)
    if count != 1:
        raise SystemExit(f"STOP: {label}: expected exactly 1 match, found {count}")
    s = s.replace(old, new, 1)
    print(f"OK: {label}")

replace_once(
    '#include <dirent.h>  // POSIX directory browsing\n',
    '#include <dirent.h>  // POSIX directory browsing\n#include <stdlib.h>  // malloc(), free()\n',
    "stdlib include"
)

replace_once(
    '    uint32_t prevFB;                    // Previous GBM framebufer (during frame swapping)\n',
    '',
    "remove prevFB field"
)

replace_once(
    'static PlatformData platform = { 0 };   // Platform specific data\n',
    """static PlatformData platform = { 0 };   // Platform specific data

// Cached DRM framebuffer associated with a GBM buffer.
typedef struct {
    int fd;
    uint32_t fb;
} DrmFramebufferData;

static void DestroyDrmFramebuffer(struct gbm_bo *bo, void *data)
{
    (void)bo;

    DrmFramebufferData *framebufferData = data;
    if (framebufferData)
    {
        if (framebufferData->fb != 0)
            drmModeRmFB(framebufferData->fd, framebufferData->fb);

        free(framebufferData);
    }
}
""",
    "framebuffer cache callback"
)

replace_once(
    '    platform.prevBO = NULL;\n    platform.prevFB = 0;\n',
    '    platform.prevBO = NULL;\n',
    "remove prevFB initialization"
)

swap = """void SwapScreenBuffer(void)
{
    static double eglSum = 0.0, lockSum = 0.0, crtcSum = 0.0; // [swap-split]
    static int swaps = 0;
    const double t0 = GetTime();

    eglSwapBuffers(platform.device, platform.surface);
    const double t1 = GetTime();

    if (!platform.gbmSurface || (platform.fd == -1) ||
        !platform.connector || !platform.crtc)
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

        int result = drmModeAddFB(
            platform.fd,
            platform.connector->modes[platform.modeIndex].hdisplay,
            platform.connector->modes[platform.modeIndex].vdisplay,
            24, 32,
            gbm_bo_get_stride(bo),
            gbm_bo_get_handle(bo).u32,
            &framebufferData->fb
        );

        if (result != 0)
        {
            TRACELOG(LOG_ERROR, "DISPLAY: drmModeAddFB() failed with result: %d", result);
            free(framebufferData);
            gbm_surface_release_buffer(platform.gbmSurface, bo);
            return;
        }

        gbm_bo_set_user_data(bo, framebufferData, DestroyDrmFramebuffer);
    }

    const double t2 = GetTime();

    int result = drmModeSetCrtc(
        platform.fd,
        platform.crtc->crtc_id,
        framebufferData->fb,
        0, 0,
        &platform.connector->connector_id,
        1,
        &platform.connector->modes[platform.modeIndex]
    );

    if (result != 0)
        TRACELOG(LOG_ERROR, "DISPLAY: drmModeSetCrtc() failed with result: %d", result);

    eglSum += t1 - t0;
    lockSum += t2 - t1;
    crtcSum += GetTime() - t2;

    if (++swaps == 50)
    {
        fprintf(stderr,
            "[swap-split] per frame ms: eglSwap=%.1f lock+addfb=%.1f setcrtc=%.1f\\n",
            eglSum * 20.0, lockSum * 20.0, crtcSum * 20.0);

        eglSum = lockSum = crtcSum = 0.0;
        swaps = 0;
    }

    if (platform.prevBO)
        gbm_surface_release_buffer(platform.gbmSurface, platform.prevBO);

    platform.prevBO = bo;
}"""

pattern = r'(?ms)^void SwapScreenBuffer\(void\)\n\{.*?^\}'
s, count = re.subn(pattern, lambda _: swap, s)
if count != 1:
    raise SystemExit(f"STOP: SwapScreenBuffer definition: expected 1 match, found {count}")
print("OK: SwapScreenBuffer definition")

close = """void ClosePlatform(void)
{
    // Restore the original display before releasing cached framebuffers.
    if (platform.crtc && platform.connector)
    {
        drmModeSetCrtc(platform.fd, platform.crtc->crtc_id, platform.crtc->buffer_id,
            platform.crtc->x, platform.crtc->y,
            &platform.connector->connector_id, 1, &platform.crtc->mode);
    }

    if (platform.prevBO)
    {
        gbm_surface_release_buffer(platform.gbmSurface, platform.prevBO);
        platform.prevBO = NULL;
    }

    // Buffer destruction callbacks remove cached FBs while the DRM fd is open.
    if (platform.gbmSurface)
    {
        gbm_surface_destroy(platform.gbmSurface);
        platform.gbmSurface = NULL;
    }

    if (platform.gbmDevice)
    {
        gbm_device_destroy(platform.gbmDevice);
        platform.gbmDevice = NULL;
    }

    if (platform.connector)
    {
        drmModeFreeConnector(platform.connector);
        platform.connector = NULL;
    }

    if (platform.crtc)
    {
        drmModeFreeCrtc(platform.crtc);
        platform.crtc = NULL;
    }

    if (platform.fd != -1)
    {
        close(platform.fd);
        platform.fd = -1;
    }

    // Close surface, context and display
    if (platform.device != EGL_NO_DISPLAY)
    {
        if (platform.surface != EGL_NO_SURFACE)
        {
            eglDestroySurface(platform.device, platform.surface);
            platform.surface = EGL_NO_SURFACE;
        }

        if (platform.context != EGL_NO_CONTEXT)
        {
            eglDestroyContext(platform.device, platform.context);
            platform.context = EGL_NO_CONTEXT;
        }

        eglTerminate(platform.device);
        platform.device = EGL_NO_DISPLAY;
    }

    CORE.Window.shouldClose = true;

    if (platform.mouseFd != -1)
    {
        close(platform.mouseFd);
        platform.mouseFd = -1;
    }

    for (int i = 0; i < platform.gamepadCount; i++)
    {
        close(platform.gamepadStreamFd[i]);
        platform.gamepadStreamFd[i] = -1;
    }

    if (platform.keyboardFd != -1)
    {
        close(platform.keyboardFd);
        platform.keyboardFd = -1;
    }
}"""

pattern = r'(?ms)^void ClosePlatform\(void\)\n\{.*?^\}'
s, count = re.subn(pattern, lambda _: close, s)
if count != 1:
    raise SystemExit(f"STOP: ClosePlatform definition: expected 1 match, found {count}")
print("OK: ClosePlatform definition")

if "prevFB" in s:
    raise SystemExit("STOP: unexpected prevFB reference remains")

dst.write_text(s)
print("Patch generated successfully.")
PY

# Only replace source after all checks succeed.
sudo cp "$TMP" "$SOURCE"

echo
echo "Patch applied. Verify with:"
echo "  grep -nE 'prevFB|prevBO|DrmFramebufferData|drmModeAddFB|gbm_bo_(get|set)_user_data' '$SOURCE'"
echo
echo "NOTE: This script applies the source patch only. It does not build or flash."
