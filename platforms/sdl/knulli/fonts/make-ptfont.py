#!/usr/bin/env python3
"""Builds a Tracker font package (System/Fonts/*.ptfont) from TrueType fonts. Needs Pillow.

    make-ptfont.py OUT.ptfont REGULAR.ttf BOLD.ttf [--grow N] [--icons New.ptfont]

The package holds the firmware's five font slots (core/libs/NewDisplay/display.cpp). The cell of
each slot is fixed by the firmware's page layouts, so a font can get heavier but not much larger:
--grow adds N pixels to the size drawn inside the same cell. Same format as the converter in
polyend/tracker-theme-editor (src/utils/fontCompiler.ts): 16-byte header, five 12-byte entries,
then per slot a 148-byte FT81x metric block and L4 glyphs (two pixels per byte).
The eight transport icons of slot 4 (codes 24..31) are copied from --icons, upstream's own package.
"""
import argparse
import struct

from PIL import Image, ImageDraw, ImageFont

# slot: size px, bold face, cell width, cell height, stride bytes, baseline row, first character
SLOTS = [(14, False, 14, 20, 7, 16, 32), (17, False, 16, 24, 8, 19, 32), (14, True, 14, 20, 7, 16, 32),
         (17, True, 18, 24, 9, 19, 24), (12, False, 12, 17, 6, 13, 17)]
DIACRITICS = "ąćęłńóśźżĄĆĘŁŃÓ"   # codes 17..31 of slot 5


def icons(path):
    b = open(path, "rb").read()
    off, size = struct.unpack_from("<II", b, 16 + 3 * 12)
    assert b[:4] == b"PTFN" and b[off + 24] == 18, "not the package the icons come from"
    return b[off + 148:off + 148 + 8 * 216]


def slot(index, regular, bold, grow, icon_data):
    size, is_bold, cell_w, cell_h, stride, baseline, first = SLOTS[index]
    font = ImageFont.truetype(bold if is_bold else regular, size + grow)
    widths = bytearray(128)
    glyphs = bytearray()
    for code in range(first, 127):
        if index == 3 and code < 32:
            widths[code] = 18
            glyphs += icon_data[(code - 24) * 216:(code - 23) * 216]
            continue
        ch = DIACRITICS[code - 17] if code < 32 else chr(code)
        widths[code] = min(max(round(font.getlength(ch)), 1), cell_w)
        img = Image.new("L", (stride * 2, cell_h), 0)
        ImageDraw.Draw(img).text((0, baseline), ch, font=font, fill=255, anchor="ls")
        px = img.tobytes()
        for i in range(0, len(px), 2):
            a = px[i] >> 4 if i % (stride * 2) < cell_w else 0
            b = px[i + 1] >> 4 if i % (stride * 2) + 1 < cell_w else 0
            glyphs.append(a << 4 | b)
    return bytes(widths) + struct.pack("<IIIII", 2, stride, cell_w, cell_h, 0) + bytes(glyphs)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out"); ap.add_argument("regular"); ap.add_argument("bold")
    ap.add_argument("--grow", type=int, default=0)
    ap.add_argument("--icons", required=True)
    a = ap.parse_args()
    blocks = [slot(i, a.regular, a.bold, a.grow, icons(a.icons)) for i in range(5)]
    head = bytearray(b"PTFN" + struct.pack("<HH", 1, 5) + bytes(8))
    off = 16 + 5 * 12
    for i, blk in enumerate(blocks):
        head += struct.pack("<IIHH", off, len(blk), i + 1, 2)
        off += len(blk)
    with open(a.out, "wb") as f:
        f.write(bytes(head) + b"".join(blocks))
    print(a.out, off, "bytes")


if __name__ == "__main__":
    main()
