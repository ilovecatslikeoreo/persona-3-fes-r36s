#!/bin/bash
# dtx_diag.sh - adds DIAGNOSTIC LOGGING ONLY (no behaviour change) to cri_dtx.cpp.
# Everything it adds prints only when PS2X_DTX_LOG is set.
# Run from ~ in WSL (after: sed -i 's/\r$//' dtx_diag.sh)
# Safe: aborts without touching the file if an anchor is not found exactly once.
set -e
F="$HOME/p3fes-r36s/trixie/work/src/ps2xIOP/src/modules/cri_dtx.cpp"
if [ ! -f "$F" ]; then echo "NOT FOUND: $F"; exit 1; fi
if grep -q 'dtx-diag' "$F"; then echo "Already patched, nothing to do."; exit 0; fi
cp "$F" "$F.bak_dtxdiag"

python3 - "$F" <<'PY'
import sys

path = sys.argv[1]
raw = open(path, newline='').read()
crlf = '\r\n' in raw
s = raw.replace('\r\n', '\n')

edits = []

# 1) commands that arrive for a renderer handle the HLE does not know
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
                                     entry[1], entry[0] & 0xFFFFu, entry[2], entry[3]);
                    }
                }"""))

# 2) every renderer creation: handle given back, channels, joints, PCM stream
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
                                         rna.stream, static_cast<unsigned>(sendWords));
                    }"""))

# 3) PCM actually pushed to a PCM stream (first 5 of stream 0, up to 400 of the others)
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

for anchor, repl in edits:
    n = s.count(anchor)
    if n != 1:
        print("ABORT: anchor found %d times (need exactly 1): %s" % (n, anchor))
        sys.exit(2)
for anchor, repl in edits:
    s = s.replace(anchor, repl)

if crlf:
    s = s.replace('\n', '\r\n')
open(path, 'w', newline='').write(s)
print("Patched OK: 3 diagnostic log points added.")
PY

echo "Backup: $F.bak_dtxdiag"
echo "Next (in the chroot): cmake --build /work/arm --target ps2_runtime"
