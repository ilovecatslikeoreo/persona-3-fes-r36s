#!/usr/bin/env bash
# DIAGNOSTIC ONLY (no behaviour change): extra log lines in cri_dtx.cpp, printed when PS2X_DTX_LOG is set.
#   [CRI_DTX] dtx-diag rna-create ...      every renderer creation (handle, channels, joints, PCM stream)
#   [CRI_DTX] dtx-diag unknown-handle ...  renderer commands sent to a handle the code does not know
#   [CRI_DTX] dtx-diag push ...            PCM pushed to a PCM stream
set -Eeuo pipefail
ROOT="$HOME/p3fes-r36s/trixie"
[ -d "$ROOT/work/arm" ] || { echo "ERROR: build folder not found" >&2; exit 1; }
sudo tee "$ROOT/work/dtxdiag.py" >/dev/null <<'PY'
import sys, shutil
p = sys.argv[1] + "/ps2xIOP/src/modules/cri_dtx.cpp"
raw = open(p, newline="").read()
if "dtx-diag" in raw:
    print("already applied")
    raise SystemExit(0)
crlf = "\r\n" in raw
s = raw.replace("\r\n", "\n")

edits = []
edits.append((
    "const auto rna = m_rna.find(entry[1]);",
    r"""const auto rna = m_rna.find(entry[1]);
                if (rna == m_rna.end())
                {
                    static const bool dtxDiagOn = std::getenv("PS2X_DTX_LOG") != nullptr;
                    static uint32_t dtxDiagCount = 0u;
                    if (dtxDiagOn && dtxDiagCount < 300u)
                    {
                        ++dtxDiagCount;
                        std::fprintf(stderr, "[CRI_DTX] dtx-diag unknown-handle=%08x cmd=%u args=%08x,%08x\n",
                                     static_cast<unsigned>(entry[1]), static_cast<unsigned>(entry[0] & 0xFFFFu),
                                     static_cast<unsigned>(entry[2]), static_cast<unsigned>(entry[3]));
                    }
                }"""))
edits.append((
    "m_rna[reply[0]] = rna;",
    r"""m_rna[reply[0]] = rna;
                    {
                        static const bool dtxDiagOn2 = std::getenv("PS2X_DTX_LOG") != nullptr;
                        if (dtxDiagOn2)
                            std::fprintf(stderr,
                                         "[CRI_DTX] dtx-diag rna-create handle=%08x channels=%u sj0=%08x sj1=%08x stream=%d sendWords=%u\n",
                                         static_cast<unsigned>(reply[0]), static_cast<unsigned>(rna.channels),
                                         static_cast<unsigned>(rna.sjuni[0]), static_cast<unsigned>(rna.sjuni[1]),
                                         static_cast<int>(rna.stream), static_cast<unsigned>(sendWords));
                    }"""))
edits.append((
    "m_framesQueued += frames;",
    r"""m_framesQueued += frames;
                        {
                            static const bool dtxDiagOn3 = std::getenv("PS2X_DTX_LOG") != nullptr;
                            static uint32_t dtxDiagPushes[kPcmStreams] = {};
                            const uint32_t dtxS = static_cast<uint32_t>(rna.stream);
                            if (dtxDiagOn3 && dtxS < kPcmStreams && dtxDiagPushes[dtxS] < (dtxS == 0u ? 5u : 400u))
                            {
                                ++dtxDiagPushes[dtxS];
                                std::fprintf(stderr, "[CRI_DTX] dtx-diag push stream=%u rate=%u ch=%u frames=%u\n", dtxS,
                                             static_cast<unsigned>(rna.sampleRate), static_cast<unsigned>(rna.channels),
                                             static_cast<unsigned>(frames));
                            }
                        }"""))
for a, r in edits:
    n = s.count(a)
    if n != 1:
        raise SystemExit("unexpected source (%d matches for: %s), nothing changed" % (n, a))
for a, r in edits:
    s = s.replace(a, r)
if crlf:
    s = s.replace("\n", "\r\n")
shutil.copyfile(p, p + ".bak_dtxdiag")
open(p, "w", newline="").write(s)
print("dtx diagnostics added")
PY
sudo unshare --mount --propagation private bash -c '
    set -e
    mount -t proc proc "$1/proc"
    mount --rbind /dev "$1/dev"
    chroot "$1" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin sh -ec "
        python3 -I /work/dtxdiag.py /work/src
        cmake --build /work/arm --target ps2_runtime --parallel 4
        aarch64-linux-gnu-strip -o /work/libps2_runtime.so /work/arm/ps2xRuntime/libps2_runtime.so"
' _ "$ROOT" </dev/null
cp "$ROOT/work/libps2_runtime.so" "$HOME/libps2_runtime.so"
if grep -aq "dtx-diag" "$HOME/libps2_runtime.so"; then
    echo "OK: diagnostic strings are in the new library"
else
    echo "WARNING: diagnostic strings NOT found in the library, the IOP code may not have been rebuilt" >&2
fi
echo "DONE: $HOME/libps2_runtime.so"
