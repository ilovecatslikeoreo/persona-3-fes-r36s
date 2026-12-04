#!/usr/bin/env bash
# EXPERIMENTAL R36S (aarch64, dArkOSen) build of p3fes-recompiled, for WSL2 Ubuntu/Debian.
# Usage:  bash build_r36s.sh /path/to/your_SLUS-21621.iso
# Output: ~/p3fes-r36s/sdcard/ (copy its contents into the console's ports folder)
set -Eeuo pipefail
COMMIT=c9134fed75c606c6dd21b3670f4e16eef41e343c
SHA=3929cd7c02be944f25ec6b924e5f1eab9bc5e9cb
W="$HOME/p3fes-r36s"; ROOT="$W/trixie"
die() { echo "ERROR: $*" >&2; exit 1; }
trap 'echo "ERROR: stopped at line $LINENO. Logs: $W/*.log" >&2' ERR

[ $# -eq 1 ] && [ -f "$1" ] || die "usage: bash build_r36s.sh /path/to/game.iso"
[ "$(id -u)" -ne 0 ] || die "run as your normal user, not with sudo"
[ "$(uname -m)" = x86_64 ] || die "this script expects an x86-64 PC"
ISO=$(readlink -f "$1")
mkdir -p "$W"
case "$(stat -f -c %T "$W")" in v9fs|9p|drvfs) die "your Linux home is on a Windows drive" ;; esac
[ "$(df -Pk "$W" | awk 'NR==2{print $4}')" -gt 31457280 ] || echo "WARNING: under 30 GB free"

echo "== 1/6 PC tools"
sudo apt-get update
sudo apt-get install -y debootstrap debian-archive-keyring p7zip-full util-linux

echo "== 2/6 game files"
rm -rf "$W/iso"; mkdir -p "$W/iso"
7z x -y -o"$W/iso" "$ISO" > "$W/extract.log"
pick() { find "$W/iso" -maxdepth 1 -iname "$1" -print -quit; }
for f in SLUS_216.21 SYSTEM.CNF LIB31 DATA.CVM BTL.CVM BGM.CVM; do
    [ -n "$(pick "$f")" ] || die "$f not found in the ISO (see $W/extract.log)"
done
[ "$(sha1sum "$(pick SLUS_216.21)" | cut -d' ' -f1)" = "$SHA" ] || die "wrong game version (SHA-1 mismatch)"

echo "== 3/6 Debian Trixie build system (same release as the console)"
if [ ! -f "$ROOT/.ready" ]; then
    sudo rm -rf --one-file-system "$ROOT"
    sudo debootstrap --variant=minbase trixie "$ROOT" http://deb.debian.org/debian
    sudo touch "$ROOT/.ready"
fi
sudo mkdir -p "$ROOT/work"
sudo cp /etc/resolv.conf "$ROOT/etc/resolv.conf"
sudo cp "$(pick SLUS_216.21)" "$ROOT/work/SLUS_216.21"

sudo tee "$ROOT/work/fixes.patch" >/dev/null <<'PATCH_END'
diff --git a/p3fes/native_renderer/renderer_raylib.cpp b/p3fes/native_renderer/renderer_raylib.cpp
index 2edca05..dc84fbb 100644
--- a/p3fes/native_renderer/renderer_raylib.cpp
+++ b/p3fes/native_renderer/renderer_raylib.cpp
@@ -8,7 +8,13 @@
 #include <raylib.h>
 #include <raymath.h>
 #include <rlgl.h>
+#if defined(GRAPHICS_API_OPENGL_ES2)
+#include <GLES3/gl3.h>
+#define P3_GLSL "#version 300 es\nprecision highp float;\nprecision highp int;\n"
+#else
 #include <external/glad.h>
+#define P3_GLSL "#version 330\n"
+#endif
 
 #include <algorithm>
 #include <array>
@@ -49,8 +55,7 @@ FitViewport fitViewport(float sourceWidth, float sourceHeight)
     return {(hostWidth - width) / 2, (hostHeight - height) / 2, width, height};
 }
 
-constexpr const char *kStateVertexShader = R"(#version 330
-in vec3 vertexPosition;
+constexpr const char *kStateVertexShader = P3_GLSL R"(in vec3 vertexPosition;
 in vec2 vertexTexCoord;
 in vec4 vertexColor;
 out vec2 fragTexCoord;
@@ -71,8 +76,7 @@ void main()
 }
 )";
 
-constexpr const char *kStateFragmentShader = R"(#version 330
-in vec2 fragTexCoord;
+constexpr const char *kStateFragmentShader = P3_GLSL R"(in vec2 fragTexCoord;
 in vec4 fragColor;
 flat in vec4 fragFlatColor;
 in float fragFogCoord;
@@ -688,7 +692,7 @@ public:
         if (depthBuffer)
         {
             glDepthMask(GL_TRUE);
-            glClearDepth(1.0);
+            glClearDepthf(1.0);
             mask |= GL_DEPTH_BUFFER_BIT;
         }
         glClear(mask);
diff --git a/ps2xRuntime/src/lib/gs/gs_host_present.cpp b/ps2xRuntime/src/lib/gs/gs_host_present.cpp
index 187c035..df0248b 100644
--- a/ps2xRuntime/src/lib/gs/gs_host_present.cpp
+++ b/ps2xRuntime/src/lib/gs/gs_host_present.cpp
@@ -9,6 +9,7 @@
 #include "runtime/ps2_perf.h"
 #include "ps2_log.h"
 
+#include <cmath>
 #include <algorithm>
 #include <chrono>
 #include <cstdio>
PATCH_END

sudo tee "$ROOT/work/inside.sh" >/dev/null <<'INSIDE_END'
#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
dpkg --add-architecture arm64
apt-get update
apt-get install -y build-essential crossbuild-essential-arm64 cmake ninja-build git \
    ca-certificates pkg-config python3 \
    libdrm-dev:arm64 libgbm-dev:arm64 libegl-dev:arm64 libgles-dev:arm64
cd /work
[ -d src/.git ] || git clone https://github.com/frangarcj/p3fes-recompiled src
git -C src checkout -f @@COMMIT@@
git -C src apply /work/fixes.patch

mem=$(awk '/MemTotal/{print int($2/1048576)}' /proc/meminfo)
J=$(( mem / 2 )); [ "$J" -ge 1 ] || J=1; [ "$J" -le "$(nproc)" ] || J=$(nproc)

echo "== 4/6 recompiling the game code to C++"
cmake -S src -B host -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DPS2X_BUILD_RECOMP=ON -DPS2X_BUILD_RUNTIME=OFF -DPS2X_BUILD_ANALYZER=OFF
cmake --build host --target ps2_recomp --parallel "$J"
rm -rf recomp; mkdir recomp
cp src/p3fes/p3fes.toml src/p3fes/p3fes_map.csv SLUS_216.21 recomp/
bin=$(find /work/host -type f -name ps2_recomp -perm -u+x -print -quit)
( cd recomp && "$bin" p3fes.toml > /work/recompile.log 2>&1 )
mkdir -p src/ps2xRuntime/src/runner
find src/ps2xRuntime/src/runner -mindepth 1 -delete
find recomp/output -maxdepth 1 -name '*.cpp' -exec mv {} src/ps2xRuntime/src/runner/ \;
mv recomp/output/ps2_recompiled_functions.h recomp/output/ps2_recompiled_stubs.h src/ps2xRuntime/include/

echo "== 5/6 compiling for ARM64 with $J jobs (this can take hours)"
cat > arm64.cmake <<'TC'
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)
set(CMAKE_C_COMPILER aarch64-linux-gnu-gcc)
set(CMAKE_CXX_COMPILER aarch64-linux-gnu-g++)
set(ENV{PKG_CONFIG_LIBDIR} /usr/lib/aarch64-linux-gnu/pkgconfig:/usr/share/pkgconfig)
TC
cmake -S src -B arm -G Ninja -DCMAKE_TOOLCHAIN_FILE=/work/arm64.cmake \
    -DCMAKE_BUILD_TYPE=Release -DPLATFORM=DRM -DGRAPHICS=GRAPHICS_API_OPENGL_ES2 \
    -DCMAKE_CXX_FLAGS=-DGRAPHICS_API_OPENGL_ES2 -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DPS2X_ENABLE_FFMPEG=OFF -DPS2X_ENABLE_LTO=OFF -DPS2X_ENABLE_DEBUG_UI=OFF \
    -DPS2X_BUILD_RECOMP=OFF -DPS2X_BUILD_ANALYZER=OFF -DP3FES_BUILD_NATIVE_VIEWER=OFF
cmake --build arm --target ps2EntryRunner --parallel "$J" 2>&1 | tee /work/arm-build.log

rm -rf out; mkdir -p out/libs
exe=$(find arm -type f -name ps2EntryRunner -print -quit)
lib=$(find arm -type f -name libps2_runtime.so -print -quit)
cp "$exe" out/; cp "$lib" out/libs/
aarch64-linux-gnu-strip out/ps2EntryRunner out/libs/libps2_runtime.so
INSIDE_END
sudo sed -i "s/@@COMMIT@@/$COMMIT/" "$ROOT/work/inside.sh"

# Private mount namespace: the mounts disappear by themselves when the build ends.
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i HOME=/root PATH=/usr/sbin:/usr/bin:/sbin:/bin bash /work/inside.sh
' _ "$ROOT" 2>&1 | tee "$W/build.log"

echo "== 6/6 packaging"
P="$W/sdcard/p3fes"
rm -rf "$W/sdcard"; mkdir -p "$P"
cp -r "$ROOT/work/out/." "$P/"
for f in SLUS_216.21 SYSTEM.CNF LIB31; do cp -r "$(pick "$f")" "$P/$f"; done
for f in "$W"/iso/*.[Cc][Vv][Mm]; do n=$(basename "$f"); cp "$f" "$P/${n^^}"; done
cat > "$W/sdcard/Persona 3 FES.sh" <<'LAUNCH_END'
#!/bin/bash
cd "$(dirname "$(readlink -f "$0")")/p3fes" || exit 1
export LD_LIBRARY_PATH="$PWD/libs:${LD_LIBRARY_PATH:-}"
export PS2X_CALLBACK_STACK_TOP=0x100000
export P3FES_NATIVE_RW=1
export PS2X_HIDE_DEBUG_UI=1
./ps2EntryRunner "$PWD/SLUS_216.21" > log.txt 2>&1
echo "exit code: $?" >> log.txt
LAUNCH_END
chmod +x "$W/sdcard/Persona 3 FES.sh" "$P/ps2EntryRunner"
echo "DONE. Copy everything in $W/sdcard/ into the console's ports folder."
