#!/usr/bin/env python3
"""Writes the four Catppuccin themes for the Tracker firmware (System/Themes/*.json) next to this file.

Palette: Catppuccin (https://catppuccin.com), MIT licence, see Catppuccin-LICENSE.txt.
The mapping from palette roles to the firmware's colour keys is in theme() below; change it there
and run this script again rather than editing the JSON files.
"""
import json
import os

NAMES = ("rosewater flamingo pink mauve red maroon peach yellow green teal sky sapphire blue lavender "
         "text subtext1 subtext0 overlay2 overlay1 overlay0 surface2 surface1 surface0 base mantle crust").split()
FLAVOURS = {
    "Latte": "dc8a78 dd7878 ea76cb 8839ef d20f39 e64553 fe640b df8e1d 40a02b 179299 04a5e5 209fb5 1e66f5 7287fd "
             "4c4f69 5c5f77 6c6f85 7c7f93 8c8fa1 9ca0b0 acb0be bcc0cc ccd0da eff1f5 e6e9ef dce0e8",
    "Frappe": "f2d5cf eebebe f4b8e4 ca9ee6 e78284 ea999c ef9f76 e5c890 a6d189 81c8be 99d1db 85c1dc 8caaee babbf1 "
              "c6d0f5 b5bfe2 a5adce 949cbb 838ba7 737994 626880 51576d 414559 303446 292c3c 232634",
    "Macchiato": "f4dbd6 f0c6c6 f5bde6 c6a0f6 ed8796 ee99a0 f5a97f eed49f a6da95 8bd5ca 91d7e3 7dc4e4 8aadf4 b7bdf8 "
                 "cad3f5 b8c0e0 a5adcb 939ab7 8087a2 6e738d 5b6078 494d64 363a4f 24273a 1e2030 181926",
    "Mocha": "f5e0dc f2cdcd f5c2e7 cba6f7 f38ba8 eba0ac fab387 f9e2af a6e3a1 94e2d5 89dceb 74c7ec 89b4fa b4befe "
             "cdd6f4 bac2de a6adc8 9399b2 7f849c 6c7086 585b70 45475a 313244 1e1e2e 181825 11111b",
}


def mix(a, b, t):
    """Colour a moved the fraction t towards b."""
    pa, pb = (int(a[i:i + 2], 16) for i in (1, 3, 5)), (int(b[i:i + 2], 16) for i in (1, 3, 5))
    return "#" + "".join("%02x" % round(x + (y - x) * t) for x, y in zip(pa, pb))


def theme(flavour, c):
    dim = lambda colour: mix(colour, c["base"], 0.6)   # a note of a track that is not in focus
    box = {"text": c["text"], "frame": c["surface1"], "text2": c["yellow"]}
    lst = {"frameNormal": c["surface1"], "frameSelect": c["mauve"], "scrollbar": c["surface2"],
           "background": c["mantle"], "textNormal": c["text"], "textSelect": c["text"], "scrollbarTrack": c["crust"]}
    return {
        "name": "Catppuccin " + flavour, "base": "Original", "background": c["base"],
        "topBar": dict(box, background=c["mantle"]),
        "songTimer": dict(box, background=c["crust"]),
        "labels": {
            "active": {"text": c["text"], "background": c["surface0"], "frame": c["surface1"], "text2": c["yellow"]},
            "inactive": {"text": c["overlay2"], "background": c["base"], "frame": c["surface0"], "text2": c["overlay2"]},
            "activeButton": {"text": c["text"], "background": c["surface0"], "frame": c["green"], "text2": c["text"]},
            "inactiveButton": {"text": c["overlay2"], "background": c["base"], "frame": c["maroon"], "text2": c["overlay2"]},
            "highlightedButton": {"text": c["base"], "background": c["mauve"], "frame": c["mauve"], "text2": c["base"]},
            "redButton": {"text": c["base"], "background": c["red"], "frame": c["red"], "text2": c["base"]},
        },
        "moreButton": {"text": c["text"], "background": c["surface0"], "activeDot": c["mauve"], "inactiveDot": c["surface2"]},
        "keyboard": {"keyBackground": c["mantle"], "text": c["text"], "activeKey": c["surface2"]},
        "editBox": {"text": c["text"], "boxBackground": c["crust"], "frame": c["blue"]},
        "bottomButtons": {"text": c["subtext1"], "background": c["mantle"], "frame": c["surface1"]},
        "patternTracker": {
            "trackName": c["subtext0"], "background": c["base"],
            "note": c["blue"], "instrument": c["yellow"], "fx1": c["mauve"], "fx2": c["teal"],
            "inactiveNote": dim(c["blue"]), "inactiveInstrument": dim(c["yellow"]),
            "inactiveFx1": dim(c["mauve"]), "inactiveFx2": dim(c["teal"]),
            "selection": c["overlay0"], "gridDivider": c["mantle"], "inactiveTrack": c["crust"],
            "playhead": c["peach"], "selectionText": c["text"], "verticalDivider": c["surface0"],
            "stepNumber": c["overlay1"], "greenMode": c["green"], "unfocusedTrack": c["mantle"],
            "activeTrack": c["base"], "trackEnd": c["peach"],
        },
        "songPlayer": {
            "text": c["text"], "activeBlock": c["mauve"], "scrollbar": c["surface2"], "background": c["mantle"],
            "inactiveText": c["overlay1"], "editMode": c["green"], "scrollbarBackground": c["crust"],
            "playhead": c["green"], "emptyTrack": c["crust"], "playheadActive": c["green"],
        },
        "waveform": {
            "audio": c["text"], "background": c["crust"], "progress": {"text": c["text"], "cursor": c["peach"]},
            "sliceMarker": c["peach"], "activeSlice": c["surface2"], "slicePlayhead": c["green"],
        },
        "frames": {"active": c["mauve"], "inactive": c["surface1"], "green": c["green"]},
        "popups": {
            "stepTitle": {"text": c["base"], "background": c["mauve"], "frame": c["mauve"]},
            "stepList": lst,
            "note": {"padBackground": c["mantle"], "padText": c["text"], "selectionFrame": c["mauve"]},
            "noteKeyboard": {"text": c["text"], "background": c["base"], "activeText": c["yellow"]},
            "dialog": {"text": c["text"], "background": c["surface0"], "frame": c["mauve"]},
        },
        "bars": {
            "active": {"primary": c["mauve"], "container": c["mantle"], "background": c["surface0"]},
            "sampleLoaderNormal": {"primary": c["text"], "container": c["mantle"], "background": c["surface0"]},
        },
        "lists": {"active": lst, "inactive": dict(lst, frameSelect=c["surface2"]), "projectActive": lst,
                  "sampleLoader": lst, "sampleLoaderInactive": dict(lst, frameSelect=c["surface2"])},
        "accents": {"white": c["text"], "red": c["red"], "orange": c["peach"], "yellow": c["yellow"],
                    "green": c["green"], "cyan": c["sky"], "grey": c["overlay1"]},
        "miniMenu": {"text": c["text"], "boxBackground": c["surface0"], "selectedBox": c["surface1"],
                     "background": c["base"], "frame": c["mauve"], "inactiveDot": c["surface2"], "activeDot": c["mauve"]},
    }


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    for flavour, row in FLAVOURS.items():
        colours = dict(zip(NAMES, ("#" + h for h in row.split())))
        assert len(colours) == 26
        with open(os.path.join(here, "Catppuccin %s.json" % flavour), "w") as f:
            json.dump(theme(flavour, colours), f, indent=2)
            f.write("\n")
        print("wrote Catppuccin %s.json" % flavour)
