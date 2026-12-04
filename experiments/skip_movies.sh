#!/usr/bin/env bash
# Skips every movie by reporting it to the game as finished.
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/src" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/skip.py" >/dev/null <<'PY'
p = "/work/src/ps2xRuntime/src/lib/game_overrides/p3fes_renderware.cpp"
s = open(p).read()
if "[movie-skip]" in s:
    print("already applied")
    raise SystemExit(0)
anchor = "            const bool activeMovie = phase == 3 || phase == 4;\n"
if s.count(anchor) != 1:
    raise SystemExit("unexpected source, nothing changed")
skip = """            if (phase == 2)
            {
                const int16_t finished = 0;
                std::memcpy(rdram + state + 484u, &finished, sizeof(finished));
                uint32_t standalone = 0u;
                readGuest(rdram, state + 500u, standalone);
                std::fprintf(stderr, "[movie-skip] skipped a movie, standalone=%u\\n", standalone);
                p3fes_native_present::setHostPresentationPaused(false);
                ctx->r[2] = standalone ? _mm_set1_epi32(-1) : _mm_setzero_si128();
                ctx->pc = reg32(ctx, 31u);
                return;
            }
"""
open(p, "w").write(s.replace(anchor, skip + anchor))
print("patched")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/skip.py
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
echo "DONE: $HOME/libps2_runtime.so"
