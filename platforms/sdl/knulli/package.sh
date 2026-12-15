#!/bin/sh
# Stages the KNULLI port from a finished build (platforms/sdl/knulli/build.sh) and zips it.
#   [VERSION=2026.12.1] platforms/sdl/knulli/package.sh
#       -> build-knulli/port/{PolyBrik.sh,polybrik/} and dist/PolyBrik-KNULLI-<version or commit hash>.zip
# Strip and checksums run in the build container, so the result is the same on macOS and Linux hosts.
set -eu
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
HASH="$(git -C "$ROOT" rev-parse --short=7 HEAD 2>/dev/null || echo unknown)"
ORIGIN="$(git -C "$ROOT" remote get-url origin 2>/dev/null || echo unknown)"
VERSION="${VERSION:-}"
[ -f "$ROOT/build-knulli/app/tracker-sdl" ] && [ -f "$ROOT/build-knulli/psyn/CHIP.psyn" ] && [ -f "$ROOT/build-knulli/psyn/OXIDE.psyn" ] || { echo "no build-knulli/app/tracker-sdl: run platforms/sdl/knulli/build.sh first"; exit 1; }
docker run --rm -v "$ROOT":/src -e HASH="$HASH" -e ORIGIN="$ORIGIN" -e VERSION="$VERSION" polybrick-knulli-build sh -euc '
    P=build-knulli/port; A=$P/polybrik; K=platforms/sdl/knulli/port
    rm -rf "$P"; mkdir -p "$A/licenses"
    cp "$K/PolyBrik.sh" "$P/"
    arm-linux-gnueabihf-strip -o "$A/tracker-sdl" build-knulli/app/tracker-sdl
    chmod +x "$P/PolyBrik.sh" "$A/tracker-sdl"
    # Content as firmware 1.1.0 lays out the card: its System folder, the factory synth plugins
    # in System/Synths, and the patches the port ships beside the ones from upstream.
    mkdir -p "$A/content"
    cp -R platforms/sdl/pak/content/Samples "$A/content/Samples"
    cp -R tracker-ce/sd-card/System "$A/content/System"
    find "$A/content" -name .gitkeep -delete
    cp tracker-ce/synth/prebuilt/*.psyn build-knulli/psyn/CHIP.psyn build-knulli/psyn/OXIDE.psyn "$A/content/System/Synths/"
    cp -R platforms/sdl/pak/content/Patches/. "$A/content/System/Synths/Patches/"
    cp platforms/sdl/knulli/themes/*.json "$A/content/System/Themes/"
    cp platforms/sdl/knulli/fonts/*.ptfont "$A/content/System/Fonts/"
    (cd "$A/content" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 md5sum | md5sum | cut -d" " -f1) > "$A/content.version"
    cp "$K/README.txt" LICENSE "$A/"
    cp "$K/menu-entry.sh" "$K/gamelist-entry.xml" "$A/"
    cp platforms/sdl/golden/legend-base.png "$A/menu.png"
    chmod +x "$A/menu-entry.sh"
    cp licenses/* "$A/licenses/"
    cp tracker-ce/LICENSE "$A/licenses/TrackerCE-LICENSE.txt"
    cp tracker-ce/NOTICE.md "$A/licenses/TrackerCE-NOTICE.md"
    cp platforms/sdl/knulli/themes/Catppuccin-LICENSE.txt "$A/licenses/"
    cp platforms/sdl/knulli/fonts/Fonts-LICENSE.txt "$A/licenses/"
    cp tracker-ce/synth/prebuilt/LICENSE-PROPRIETARY.txt "$A/licenses/Polyend-synth-plugins-LICENSE.txt"
    printf "Source: %s\nCommit: %s\nBuild: platforms/sdl/knulli/build.sh, then package.sh\n" "$ORIGIN" "$HASH" > "$A/SOURCE.txt"
    [ -z "$VERSION" ] || printf "Version: %s\n" "$VERSION" >> "$A/SOURCE.txt"
    file "$A/tracker-sdl" | grep -q "ELF 32-bit.*ARM.*statically linked.*stripped"
    bash -n "$P/PolyBrik.sh"
    bash -n "$A/menu-entry.sh"
'
mkdir -p "$ROOT/dist"
ZIP="$ROOT/dist/PolyBrik-KNULLI-${VERSION:-$HASH}.zip"
rm -f "$ZIP"
(cd "$ROOT/build-knulli/port" && zip -q -r -X "$ZIP" PolyBrik.sh polybrik)
ls -la "$ZIP"
