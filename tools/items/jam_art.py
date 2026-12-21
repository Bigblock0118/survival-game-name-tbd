"""Chunky voxel art for berry jam (asked for by Block, 2026-12-21: questions
1463 and 1497, jam that keeps): a small clay jar of jam with a cloth cover
tied on, for raspberry or blackberry jam and for elderberry jam.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, standing on the ground. From them this script writes the 64x64 inventory
icons (`assets/textures/items/<id>.png`, drawn with the art generator's
isometric box renderer) and the ground models (`assets/models/voxel_items.json`,
metres, centred on x and z with the base at y = 0).

usage (from the repository root):
  python3 -I tools/items/jam_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import random
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/jam_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

CLAY = [(176, 124, 84), (158, 108, 72), (192, 140, 96)]
CLOTH = [(226, 214, 186), (210, 198, 170)]
STRING = (122, 90, 56)
RED = [(150, 28, 46), (128, 22, 40), (176, 44, 62)]
PURPLE = [(78, 34, 98), (62, 28, 80), (104, 54, 126)]


def jar(jam):
    """A squat open clay jar of jam, heaped above the rim, a tied cloth cover lying beside it."""
    b = []
    b.append([-3.4, 0.0, -3.4, 3.4, 0.8, 3.4, CLAY[1]])        # base
    for (x0, z0, x1, z1) in [(-3.8, -3.8, 3.8, -2.6), (-3.8, 2.6, 3.8, 3.8), (-3.8, -2.6, -2.6, 2.6), (2.6, -2.6, 3.8, 2.6)]:
        b.append([x0, 0.8, z0, x1, 4.4, z1, CLAY[0]])          # walls
    b.append([-3.8, 4.4, -3.8, 3.8, 5.0, -3.0, CLAY[2]])       # rim, back
    b.append([-3.8, 4.4, 3.0, 3.8, 5.0, 3.8, CLAY[2]])         # rim, front
    b.append([-3.8, 4.4, -3.0, -3.0, 5.0, 3.0, CLAY[2]])       # rim, left
    b.append([3.0, 4.4, -3.0, 3.8, 5.0, 3.0, CLAY[2]])         # rim, right
    b.append([-2.6, 0.8, -2.6, 2.6, 4.8, 2.6, jam[0]])         # jam filling
    b.append([-2.2, 4.8, -2.2, 2.2, 5.4, 2.2, jam[2]])         # heaped jam
    b.append([-1.2, 5.4, -1.2, 1.2, 5.8, 1.2, jam[2]])
    b.append([-1.8, 4.9, 3.8, 0.6, 5.3, 4.1, jam[1]])          # a drip over the rim
    b.append([5.0, 0.0, -2.2, 9.6, 0.5, 2.4, CLOTH[0]])        # cloth cover beside it
    b.append([5.6, 0.5, -1.6, 9.0, 0.9, 1.8, CLOTH[1]])
    b.append([6.6, 0.9, -0.4, 8.0, 1.3, 0.8, STRING])          # tie
    return b


BOXES = {
    "berry_jam": jar(RED),
    "elderberry_jam": jar(PURPLE),
}


def finish(boxes, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx = (lo[0] + hi[0]) / 2
    cz = (lo[2] + hi[2]) / 2
    out = []
    for b in boxes:
        c = b[6]
        out.append([round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
                    round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(c))
    return out


def main():
    icons = {}
    for name, boxes in BOXES.items():
        parts = [(b[:6], b[6]) for b in boxes]
        icons[name] = pv.render(parts)
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
        print("wrote icon", name)
    with open(BOX_FILE) as f:
        data = json.load(f)
    for name, boxes in BOXES.items():
        data[name] = finish(boxes)
    out = {"_about": data.pop("_about")}
    for k in sorted(data):
        out[k] = data[k]
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print("wrote", len(BOXES), "ground models")
    if SHEET:
        cell = 256
        sheet = Image.new("RGBA", (cell * len(icons), cell + 24), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(icons):
            big = icons[name].resize((cell - 32, cell - 32), Image.NEAREST)
            sheet.alpha_composite(big, (n * cell + 16, 8))
            d.text((n * cell + 12, cell - 4), name, fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
