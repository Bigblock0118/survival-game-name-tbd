"""Chunky voxel art for threshing and crushing (asked for by Block, 2026-12-21:
"lets add juicing, threshing and crushing systems next"; questions 1480 and
1485): threshed einkorn and barley, straw, chaff, the winnowing basket, the
crushing stone, bone meal and shell grit.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, lying on the ground like the other small things. From them this script
writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn with the
    art generator's isometric box renderer (`pottery_icons_voxel.py`), and
  - the ground models, `assets/models/voxel_items.json` entries in metres,
    centred on x and z with the base at y = 0, so an item lying in the world is
    the model of its icon.
The threshing floor and crushing stone set down are drawn in the game by
`PoundingVoxels` from the same colours.

usage (from the repository root):
  python3 -I tools/items/pounding_art.py GENERATOR_DIR [SHEET.png]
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
sys.argv = [_args[0], "/tmp/pounding_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

EINKORN = [(184, 150, 92), (168, 134, 80), (198, 166, 104)]
BARLEY = [(200, 174, 112), (186, 158, 98), (212, 188, 126)]
HUSK = [(214, 192, 128), (226, 206, 146)]
STRAW = [(226, 202, 132), (208, 184, 114), (236, 216, 150), (196, 170, 104)]
CHAFF = [(218, 200, 150), (202, 182, 132), (232, 218, 176)]
GRASS = [(150, 140, 80), (128, 120, 66), (168, 156, 94)]
GRASS_D = [(108, 100, 56), (96, 88, 50)]
SAND = [(184, 158, 118), (170, 144, 106), (196, 170, 128), (160, 136, 100)]
SAND_PECK = [(150, 128, 94), (204, 180, 140)]
BONE = [(234, 228, 208), (216, 208, 186), (242, 238, 224)]
SHELL = [(74, 78, 96), (150, 150, 168), (198, 200, 212), (110, 112, 132)]


def pile(seed, n, radius, size, cols, rise=0.55, lift=0.0, flat=1.0):
    """n small cubes heaped in a rounded pile of the given radius (cm)."""
    r = random.Random(seed)
    boxes = []
    for i in range(n):
        a = r.uniform(0, 6.2832)
        d = radius * (r.random() ** 1.2)
        x = d * math.cos(a)
        z = d * math.sin(a) * 0.8
        h = rise * (radius - d) * 0.55
        s = size * r.uniform(0.85, 1.15)
        y = lift + h
        boxes.append([round(x - s / 2, 2), round(y, 2), round(z - s / 2, 2), round(x + s / 2, 2), round(y + s * flat, 2), round(z + s / 2, 2), r.choice(cols)])
    boxes.sort(key=lambda b: b[1])
    return boxes


def stalks(seed, n, length, cols, spread=5.0, lift=0.0, awns=None):
    """n long thin stalks lying roughly one way, crossing a little."""
    r = random.Random(seed)
    boxes = []
    for i in range(n):
        z = r.uniform(-spread, spread)
        x0 = -length / 2 + r.uniform(-1.5, 1.5)
        y = lift + r.uniform(0, 1.2)
        boxes.append([round(x0, 2), round(y, 2), round(z - 0.3, 2), round(x0 + length, 2), round(y + 0.5, 2), round(z + 0.3, 2), r.choice(cols)])
        if awns:
            boxes.append([round(x0 + length - 0.2, 2), round(y + 0.3, 2), round(z - 0.15, 2), round(x0 + length + 2.5, 2), round(y + 0.55, 2), round(z + 0.15, 2), r.choice(awns)])
    boxes.sort(key=lambda b: b[1])
    return boxes


def tray():
    """A wide, shallow woven grass tray with a stiff rim, open at one end."""
    boxes = []
    w, d = 15.0, 11.0
    for i in range(-int(w), int(w), 2):
        for j in range(-int(d), int(d), 2):
            if (i / w) ** 2 + (j / d) ** 2 > 1.0:
                continue
            c = GRASS[((i // 2) + (j // 2)) % 3] if ((i // 2) + (j // 2)) % 2 == 0 else GRASS_D[(i // 2) % 2]
            boxes.append([i, 0, j, i + 2, 0.8, j + 2, c])
    for k in range(36):
        a = k / 36.0 * 6.2832
        if math.cos(a) > 0.82:
            continue   # the open lip, where the grain is tipped out
        x = math.cos(a) * w
        z = math.sin(a) * d
        boxes.append([round(x - 1.1, 2), 0.6, round(z - 1.1, 2), round(x + 1.1, 2), 3.4, round(z + 1.1, 2), GRASS_D[k % 2] if k % 3 else GRASS[0]])
    return boxes


def slab():
    """A flat sandstone slab, its top pecked rough, corners knocked off."""
    boxes = []
    for i in range(-18, 18, 3):
        for j in range(-13, 13, 3):
            if abs(i) >= 15 and abs(j) >= 10:
                continue
            for y in range(0, 9, 3):
                top = y == 6 and abs(i) < 15 and abs(j) < 10
                c = SAND_PECK[(i + j) % 2] if top and (i * 7 + j * 3) % 4 == 0 else SAND[(i // 3 + j // 3 + y // 3) % 4]
                boxes.append([i, y, j, i + 3, y + 3, j + 3, c])
    return boxes


BOXES = {
    "einkorn_threshed": pile(21, 34, 4.6, 0.8, EINKORN) + pile(22, 10, 4.2, 0.6, HUSK, rise=0.45, flat=0.5),
    "barley_threshed": pile(23, 30, 4.6, 0.9, BARLEY) + stalks(24, 4, 3.0, HUSK, spread=3.5, lift=1.0),
    "straw": stalks(25, 22, 16.0, STRAW, spread=4.5),
    "chaff": pile(26, 40, 5.4, 1.1, CHAFF, rise=0.3, flat=0.35),
    "winnowing_basket": tray(),
    "crushing_stone": slab(),
    "bone_meal": pile(27, 34, 4.4, 0.8, BONE),
    "shell_grit": pile(28, 30, 4.2, 0.8, SHELL, rise=0.45, flat=0.6),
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
