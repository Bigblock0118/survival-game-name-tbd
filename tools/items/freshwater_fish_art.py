"""Coats for the river and lake fish (asked for by Kyle, 2026-12-24): the
Atlantic salmon, grayling, roach, bream, tench and burbot, and in a second round
the Arctic char, chub, dace, minnow, bullhead, barbel, rudd and sturgeon.

Each is the perch's 4-pixel-cell coat (assets/textures/entities/
surface_coat_perch.png) with its shading kept and its colours moved to the
new fish's ramp, with mottling where the real fish has it, the same way
tools/items/sea_life_art.py makes the sea fish coats.

Run from the repository root:
    python3 -I tools/items/freshwater_fish_art.py
then `godot --headless --path . --import`.
"""
import os
import random

from PIL import Image

ENT = "assets/textures/entities/"

COATS = {
    # dark, mid, light; mottle colour and share
    "salmon": ([(128, 136, 146), (176, 182, 188), (218, 222, 226)], None, 0.0),
    "grayling": ([(84, 80, 92), (146, 144, 152), (196, 194, 200)], (60, 56, 70), 0.06),
    "roach": ([(120, 128, 126), (182, 188, 186), (226, 230, 228)], None, 0.0),
    "bream": ([(92, 74, 40), (156, 128, 74), (198, 172, 110)], None, 0.0),
    "tench": ([(48, 58, 26), (86, 98, 46), (124, 134, 66)], None, 0.0),
    "burbot": ([(64, 52, 30), (118, 102, 58), (166, 150, 90)], (52, 40, 22), 0.3),
    # Second round (Kyle, 2026-12-24).
    "arctic_char": ([(52, 60, 50), (100, 108, 86), (150, 150, 120)], (196, 186, 150), 0.08),
    "chub": ([(104, 98, 70), (160, 154, 116), (206, 200, 166)], None, 0.0),
    "dace": ([(124, 132, 136), (186, 190, 192), (230, 232, 232)], None, 0.0),
    "minnow": ([(64, 70, 44), (120, 126, 86), (176, 176, 130)], (40, 44, 28), 0.12),
    "bullhead": ([(60, 50, 32), (112, 96, 64), (160, 144, 104)], (40, 32, 20), 0.35),
    "barbel": ([(84, 76, 44), (140, 128, 80), (192, 180, 130)], (70, 62, 36), 0.05),
    "rudd": ([(120, 100, 46), (184, 158, 86), (226, 206, 140)], None, 0.0),
    "sturgeon": ([(70, 74, 72), (118, 122, 118), (168, 170, 164)], None, 0.0),
}


def _lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def _ramp(pal, t):
    t = max(0.0, min(1.0, t))
    a, b, k = (pal[0], pal[1], t / 0.5) if t < 0.5 else (pal[1], pal[2], (t - 0.5) / 0.5)
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def coat(sp):
    pal, speck, share = COATS[sp]
    im = Image.open(os.path.join(ENT, "surface_coat_perch.png")).convert("RGBA")
    px = im.load()
    lums = [_lum(px[x, y]) for y in range(im.height) for x in range(im.width)]
    lo, hi = min(lums), max(lums)
    rnd = random.Random(sp)
    for cy in range(0, im.height, 4):
        for cx in range(0, im.width, 4):
            dot = speck is not None and rnd.random() < share
            for y in range(cy, cy + 4):
                for x in range(cx, cx + 4):
                    col = speck if dot else _ramp(pal, (_lum(px[x, y]) - lo) / max(1.0, hi - lo))
                    px[x, y] = col + (255,)
    im.save(os.path.join(ENT, "surface_coat_%s.png" % sp))


def main():
    for sp in COATS:
        coat(sp)
    print("river and lake fish coats written")


if __name__ == "__main__":
    main()
