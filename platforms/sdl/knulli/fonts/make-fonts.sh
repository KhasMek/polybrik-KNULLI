#!/bin/sh
# Rebuilds the four Brick fonts in this folder. Run inside the test image (Debian 12):
#   docker run --rm -v "$PWD":/src polybrick-knulli-test sh /src/platforms/sdl/knulli/fonts/make-fonts.sh
# The firmware stores the chosen font as a position in the list of System/Fonts, so adding,
# removing or renaming a shipped font moves every user's choice. Keep this set as it is.
set -eu
apt-get update -qq && apt-get install -y -qq python3-pil fonts-hack fonts-jetbrains-mono >/dev/null
cd "$(dirname "$0")"
I=../../../../tracker-ce/sd-card/System/Fonts/New.ptfont
H=/usr/share/fonts/truetype/hack/Hack-Bold.ttf
J=/usr/share/fonts/truetype/jetbrains-mono
python3 make-ptfont.py "Brick Hack.ptfont" $H $H --icons $I
python3 make-ptfont.py "Brick Hack Big.ptfont" $H $H --grow 1 --icons $I
python3 make-ptfont.py "Brick JetBrains.ptfont" $J/JetBrainsMono-Bold.ttf $J/JetBrainsMono-ExtraBold.ttf --icons $I
python3 make-ptfont.py "Brick JetBrains Big.ptfont" $J/JetBrainsMono-Bold.ttf $J/JetBrainsMono-ExtraBold.ttf --grow 1 --icons $I
