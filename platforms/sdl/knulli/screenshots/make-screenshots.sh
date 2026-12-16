#!/bin/bash
# Regenerates the README screenshots in this folder. Needs the desktop test build
# (platforms/sdl/knulli/test.sh) and the Brick build and package (build.sh, package.sh).
#   platforms/sdl/knulli/screenshots/make-screenshots.sh
# The pattern pictures come from the desktop build. The synth picture comes from the Brick
# binary under qemu-user, because the desktop build has no synth engines.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
docker run --rm --shm-size=256m -v "$ROOT":/src -e SDL_VIDEODRIVER=dummy -e SDL_AUDIODRIVER=dummy \
    polybrick-knulli-test bash -euc '
    apt-get update -qq && apt-get install -y -qq python3-pil >/dev/null
    HERE=/src/platforms/sdl/knulli/screenshots; RAW=/tmp/raw; mkdir -p $RAW
    export POLYBRIK_DEFAULT_FONT="Brick Hack Big"

    card() {
        rm -rf "$1"; mkdir -p "$1"; cp -r /src/tracker-ce/sd-card/. "$1"/
        cp /src/platforms/sdl/knulli/themes/*.json "$1"/System/Themes/
        cp /src/platforms/sdl/knulli/fonts/*.ptfont "$1"/System/Fonts/
    }
    # pattern NAME [THEME_INDEX]: the demo pattern, with the picture and the legend strip
    pattern() {
        card /tmp/sd
        keys=$(python3 $HERE/pattern-keys.py ${2:-} 2>$RAW/end); end=$(cat $RAW/end)
        timeout 120 /src/build-test/tracker-sdl --device brick-knulli --no-audio --sd /tmp/sd --no-window \
            --sim-clock --from-ready --keys "$keys" --screenshot $RAW/$1.png \
            --screenshot-strip $RAW/$1-strip.png --screenshot-at $((end + 600)) \
            --quit-after $((end + 900)) >$RAW/$1.log 2>&1
    }

    pattern default
    python3 $HERE/compose.py screen $RAW/default.png $RAW/default-strip.png $HERE/brick-pattern.png
    python3 $HERE/compose.py crop $RAW/default.png $HERE/font-brick-hack-big.png
    (unset POLYBRIK_DEFAULT_FONT; pattern original)
    python3 $HERE/compose.py crop $RAW/original.png $HERE/font-original.png

    # Positions of the four Catppuccin entries in the theme list: three built-in themes, then
    # the files sorted by name.
    names=(); for f in /tmp/sd/System/Themes/*.json; do names+=("$(basename "$f" .json)"); done
    shots=()
    for flavour in Latte Frappe Macchiato Mocha; do
        for i in "${!names[@]}"; do
            [ "${names[$i]}" = "Catppuccin $flavour" ] && index=$((i + 3))
        done
        pattern $flavour $index; shots+=($RAW/$flavour.png)
    done
    python3 $HERE/compose.py grid $HERE/catppuccin.png "${shots[@]}"

    mkdir -p /dev/shm/sd && cp -r /src/build-knulli/port/polybrik/content/. /dev/shm/sd/
    timeout 900 qemu-arm-static /src/build-knulli/app/tracker-sdl --sd /dev/shm/sd --no-window --from-ready \
        --device brick-knulli --no-audio --keys 300:instr:1500,600:up,900:up,2500:fn2,4000:plus1,4600:plus1,5200:plus1 \
        --screenshot $RAW/synth.png --screenshot-strip $RAW/synth-strip.png --screenshot-at 8000 \
        --quit-after 9000 >$RAW/synth.log 2>&1
    python3 $HERE/compose.py screen $RAW/synth.png $RAW/synth-strip.png $HERE/brick-synth.png
    ls -la $HERE/*.png
'
