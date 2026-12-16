#!/usr/bin/env python3
"""Prints a --keys script that writes a four-track demo pattern, and the script's end time on stderr.

  pattern-keys.py [THEME_INDEX]

With THEME_INDEX the script first applies that entry of Config, General, "Display theme".
Notes are (row, semitones above C0). Enter repeats the last note, so each one is entered and
then moved by the difference.
"""
import sys

TRACKS = [
    [(1, 24), (4, 24), (7, 31), (9, 22), (12, 22), (15, 29)],
    [(1, 48), (3, 51), (5, 55), (6, 58), (9, 55), (11, 51), (13, 53), (14, 50)],
    [(3, 43), (7, 43), (11, 41), (15, 41)],
    [(1, 60), (5, 55), (9, 58), (13, 53)],
]

events = []
now = 300


def key(name, count=1, gap=90):
    global now
    for _ in range(count):
        events.append(f"{now}:{name}")
        now += gap


if len(sys.argv) > 1:
    key("shift+fn4", gap=500)
    key("down", gap=500)
    key("right", gap=500)
    key("down", gap=500)
    key("right", gap=400)
    key("down", int(sys.argv[1]), gap=200)
    key("enter", gap=1500)

key("fn1", gap=400)
key("rec", gap=300)
last = 0
for index, track in enumerate(TRACKS):
    row = 1
    for first, (target, pitch) in enumerate(track):
        key("down", target - row)
        key("enter")
        key("up")
        octaves = round((pitch - last) / 12)
        rest = pitch - last - 12 * octaves
        key("plus10" if octaves > 0 else "minus10", abs(octaves))
        key("plus1" if rest > 0 else "minus1", abs(rest))
        last = pitch
        if first == 0 and index > 0:
            key("right")
            key("plus1")
            key("left")
        key("down")
        row = target + 1
    key("up", row - 1)
    if index < len(TRACKS) - 1:
        key("right", 4)
key("left", 8)
key("down", 5)
key("rec")
print(",".join(events))
print(now, file=sys.stderr)
