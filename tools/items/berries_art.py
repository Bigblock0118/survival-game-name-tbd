"""Chunky voxel art for the wild berries (asked for by Block, 2026-12-21:
"Add berry bushes"): raspberries, blackberries, elderberries, dried berries,
dried elderberries and boiled elderberries.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, lying on the ground like the other small foods. From them this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn with the
    art generator's isometric box renderer (`pottery_icons_voxel.py`), and
  - the ground models, `assets/models/voxel_items.json` entries in metres,
    centred on x and z with the base at y = 0, so an item lying in the world is
    the model of its icon.

usage (from the repository root):
  python3 -I tools/items/berries_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import os
import random
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/berries_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

RASP = [(204, 38, 62), (186, 30, 54), (222, 62, 82)]
BLACK = [(58, 36, 78), (44, 26, 62), (96, 70, 124)]
ELDER = [(78, 40, 94), (62, 32, 80), (108, 66, 128)]
STALK = [(138, 74, 88), (122, 64, 78)]
LEAF = [(70, 130, 60), (84, 148, 70)]
DRIED = [(104, 38, 46), (88, 30, 40), (126, 54, 56)]
ELDER_DRIED = [(40, 26, 44), (32, 20, 36), (62, 42, 68)]
STEW = [(70, 34, 84), (58, 28, 72), (96, 54, 116)]
JUICE = (110, 34, 90)


def pile(seed, n, radius, size, cols, rise=0.55, lift=0.0):
    """n berries (size cm cubes) heaped in a rounded pile of the given radius."""
    r = random.Random(seed)
    boxes = []
    for i in range(n):
        a = r.uniform(0, 6.2832)
        d = radius * (r.random() ** 1.2)
        x = d * __import__("math").cos(a)
        z = d * __import__("math").sin(a) * 0.8
        h = rise * (radius - d) * 0.55
        s = size * r.uniform(0.9, 1.15)
        y = lift + h
        boxes.append([round(x - s / 2, 2), round(y, 2), round(z - s / 2, 2), round(x + s / 2, 2), round(y + s, 2), round(z + s / 2, 2), r.choice(cols)])
    boxes.sort(key=lambda b: b[1])
    return boxes


def umbel(seed, n, cols, stalks):
    """A flat head of elderberries on their red-purple stalks, lying down."""
    r = random.Random(seed)
    math = __import__("math")
    boxes = [[-0.5, 0, -0.5, 0.5, 0.9, 5.5, stalks[0]], [-0.5, 0, 5.5, 0.5, 0.9, 7.2, stalks[1]]]
    for k in range(6):
        a = k * 1.05 + 0.2
        boxes.append([round(math.cos(a) * 3.2 - 0.25, 2), 0.9, round(-3.0 + math.sin(a) * 2.6 - 0.25, 2),
                      round(math.cos(a) * 3.2 + 0.25, 2), 1.4, round(-3.0 + math.sin(a) * 2.6 + 0.25, 2), stalks[k % 2]])
    for i in range(n):
        a = r.uniform(0, 6.2832)
        d = 4.2 * (r.random() ** 0.7)
        x = d * math.cos(a)
        z = -3.0 + d * math.sin(a) * 0.8
        s = r.uniform(0.9, 1.1)
        y = 1.0 + r.uniform(0, 0.9)
        boxes.append([round(x - s / 2, 2), round(y, 2), round(z - s / 2, 2), round(x + s / 2, 2), round(y + s, 2), round(z + s / 2, 2), r.choice(cols)])
    return boxes


BOXES = {
    "raspberries": pile(11, 15, 4.6, 1.5, RASP) + [[-3.8, 0, 3.2, -1.6, 0.4, 5.0, LEAF[0]], [-1.6, 0, 3.6, 0.6, 0.35, 5.4, LEAF[1]]],
    "blackberries": pile(12, 13, 4.6, 1.8, BLACK) + [[2.0, 0, 3.4, 4.2, 0.4, 5.2, LEAF[0]]],
    "elderberries": umbel(13, 44, ELDER, STALK),
    "berries_dried": pile(14, 18, 4.2, 1.0, DRIED, rise=0.4),
    "elderberries_dried": pile(15, 20, 4.2, 0.9, ELDER_DRIED, rise=0.4) + [[-3.6, 0, -4.2, 0.2, 0.35, -3.9, STALK[1]], [1.2, 0, 3.4, 4.0, 0.3, 3.7, STALK[0]]],
    "elderberries_boiled": [[-5.2, 0, -4.2, 5.2, 0.4, 4.2, JUICE]] + pile(16, 16, 3.8, 1.6, STEW, rise=0.5, lift=0.4),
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
