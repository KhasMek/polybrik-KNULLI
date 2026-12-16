#!/usr/bin/env python3
"""Builds the README images from raw screenshots.

  compose.py screen PICTURE STRIP OUT      the Brick's 1024x768 screen: picture above, legend below
  compose.py crop PICTURE OUT              the top left of the picture as the Brick shows it
  compose.py grid OUT PICTURE...           pictures side by side, two per row

The picture is stretched the way FbdevDisplayOut does it, by area averaging.
"""
import sys
from PIL import Image

SCREEN = (1024, 768)
STRIP_HEIGHT = 154


def area_axis(img, size, horizontal):
    """Area-averaged resize along one axis: repeat each pixel, then average whole groups."""
    src = img.width if horizontal else img.height
    from math import gcd
    up = size // gcd(src, size)
    out = Image.new("RGB", (size, img.height) if horizontal else (img.width, size))
    tile = 32
    span = img.height if horizontal else img.width
    for start in range(0, span, tile):
        end = min(start + tile, span)
        if horizontal:
            part = img.crop((0, start, src, end))
            big = part.resize((src * up, end - start), Image.NEAREST)
            out.paste(big.resize((size, end - start), Image.BOX), (0, start))
        else:
            part = img.crop((start, 0, end, src))
            big = part.resize((end - start, src * up), Image.NEAREST)
            out.paste(big.resize((end - start, size), Image.BOX), (start, 0))
    return out


def stretch(picture):
    height = SCREEN[1] - STRIP_HEIGHT
    return area_axis(area_axis(picture.convert("RGB"), SCREEN[0], True), height, False)


mode = sys.argv[1]
if mode == "screen":
    screen = Image.new("RGB", SCREEN)
    screen.paste(stretch(Image.open(sys.argv[2])), (0, 0))
    screen.paste(Image.open(sys.argv[3]).convert("RGB"), (0, SCREEN[1] - STRIP_HEIGHT))
    screen.save(sys.argv[4], optimize=True)
elif mode == "crop":
    stretch(Image.open(sys.argv[2])).crop((0, 0, 500, 330)).save(sys.argv[3], optimize=True)
elif mode == "grid":
    pictures = [Image.open(p).convert("RGB") for p in sys.argv[3:]]
    w, h, gap = pictures[0].width, pictures[0].height, 8
    rows = (len(pictures) + 1) // 2
    grid = Image.new("RGB", (2 * w + gap, rows * h + (rows - 1) * gap), (24, 24, 24))
    for i, picture in enumerate(pictures):
        grid.paste(picture, ((i % 2) * (w + gap), (i // 2) * (h + gap)))
    grid.save(sys.argv[2], optimize=True)
else:
    sys.exit(__doc__)
