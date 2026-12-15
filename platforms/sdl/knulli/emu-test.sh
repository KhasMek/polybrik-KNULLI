#!/bin/sh
# Runs the Brick binary (32-bit ARM) under qemu-user in the test container, without a screen:
# picks a synth engine, enters notes, plays, and fails unless the recorded audio is silent before
# the notes and not silent after. It proves the synth host loads and runs the .psyn plugins
# without a Brick. Needs build.sh and package.sh to have run.
#   platforms/sdl/knulli/emu-test.sh [OUTDIR]     (default build-knulli/emu-test)
# The card sits on /dev/shm: under qemu-user a 32-bit readdir() on the container's own filesystem
# returns nothing (64-bit directory offsets), so the firmware would find no plugins.
set -eu
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT="${1:-$ROOT/build-knulli/emu-test}"
mkdir -p "$OUT"
[ -d "$ROOT/build-knulli/port/polybrik/content" ] || { echo "no build-knulli/port: run build.sh and package.sh first"; exit 1; }
docker run --rm --shm-size=256m -v "$ROOT":/src -v "$OUT":/out polybrick-knulli-test sh -euc '
    command -v qemu-arm-static >/dev/null || (apt-get update -qq && apt-get install -y -qq qemu-user-static) >/dev/null 2>&1
    mkdir -p /dev/shm/sd && cp -r /src/build-knulli/port/polybrik/content/. /dev/shm/sd/
    # Synth instrument, Instrument page, Model up twice, back to Pattern, three notes, play.
    KEYS=300:instr:1500,600:up,900:up,2500:fn2,4000:plus1,5000:plus1,7000:fn1,8000:rec,8500:enter,8800:down,9100:down,9400:down,9700:enter,10000:down,10300:down,10600:down,10900:enter,11500:rec,12000:play
    timeout 900 qemu-arm-static /src/build-knulli/app/tracker-sdl --sd /dev/shm/sd --no-window --from-ready \
        --device brick-knulli --keys "$KEYS" --audio-file /out/play.wav \
        --screenshot /out/play.png --screenshot-at 19000 --quit-after 19500 > /out/run.log 2>&1 || { tail -5 /out/run.log; exit 1; }
    python3 - <<PY
import struct, sys, wave
w = wave.open("/out/play.wav"); n = w.getnframes(); r = w.getframerate()
d = struct.unpack("<%dh" % (n * 2), w.readframes(n))
peaks = [max(abs(x) for x in d[i * r * 2:(i + 1) * r * 2]) for i in range(n // r)]
print("peak per second:", peaks)
ok = len(peaks) >= 16 and max(peaks[:5]) == 0 and min(peaks[-4:]) > 1000
print("PASS" if ok else "FAIL: expected silence before the notes and sound at the end")
sys.exit(0 if ok else 1)
PY
'
