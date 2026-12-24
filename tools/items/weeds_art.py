"""Chunky voxel art for pulled weeds (Block, question 2242: pulling or hoeing a
farm plot's weeds gives a "weeds" item, green waste for the compost or fodder).

A loose heap of pulled plants lying on the ground: leafy green stalks, a few broad
dock-like leaves, a yellow flower head, and the roots at one end with clods of soil
still on them. Each model is a list of boxes in centimetres
(x0, y0, z0, x1, y1, z1, (r, g, b)), y up. From them this script writes the 64x64
inventory icon (`assets/textures/items/weeds.png`, drawn with the art generator's
isometric box renderer) and the ground model (`assets/models/voxel_items.json`,
metres, centred on x and z with the base at y = 0).

usage (from the repository root):
  python3 -I tools/items/weeds_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for a new icon.
"""
import json
import os
import random
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/weeds_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

STALK = [(86, 112, 50), (74, 100, 42), (98, 124, 58)]
LEAF = [(70, 112, 44), (58, 98, 36), (84, 128, 52), (64, 106, 40)]
DOCK = [(88, 118, 46), (76, 104, 40)]
ROOT = [(150, 122, 86), (132, 104, 72), (164, 138, 98)]
SOIL = [(108, 78, 50), (94, 66, 42), (120, 88, 58)]
FLOWER = (214, 182, 52)
FLOWER_DARK = (186, 150, 40)


def weeds():
    """A loose heap of pulled plants: roots and soil clods to one side (-x),
    leafy tops piled up in the middle, a flower head and a few stems sticking out."""
    r = random.Random(2242)
    boxes = []
    # Stems lying in the heap, roughly along x.
    for z, y in [(-2.4, 0.0), (-0.8, 0.0), (0.8, 0.0), (2.4, 0.0), (-1.6, 1.0), (1.6, 1.0), (0.0, 2.0)]:
        x0 = r.uniform(-4.6, -3.8)
        x1 = r.uniform(3.4, 5.2)
        boxes.append([round(x0, 2), y, round(z - 0.45, 2), round(x1, 2), y + 1.0, round(z + 0.45, 2), r.choice(STALK)])
        # Roots past the stem's base, and a clod of soil on them.
        for _ in range(2):
            rz = z + r.uniform(-0.7, 0.7)
            boxes.append([round(x0 - r.uniform(1.4, 2.2), 2), y, round(rz - 0.3, 2), round(x0, 2), y + 0.6, round(rz + 0.3, 2), r.choice(ROOT)])
        if y < 1.5:
            boxes.append([round(x0 - 1.2, 2), y, round(z - 0.9, 2), round(x0 + 0.8, 2), y + 1.4, round(z + 0.9, 2), r.choice(SOIL)])
    # Leaf clumps piled over the middle and tops of the heap.
    for _ in range(16):
        x = r.uniform(-2.2, 3.6)
        z = r.uniform(-3.2, 2.6)
        y = r.uniform(0.8, 2.8)
        sx = r.uniform(1.2, 2.2)
        sz = r.uniform(1.0, 1.8)
        boxes.append([round(x, 2), round(y, 2), round(z, 2), round(x + sx, 2), round(y + r.uniform(0.8, 1.4), 2), round(z + sz, 2), r.choice(LEAF)])
    # Two broad dock leaves on top, and a leafy tip standing up.
    boxes.append([-1.4, 3.2, -2.4, 2.0, 3.7, 0.0, DOCK[0]])
    boxes.append([0.4, 3.4, 0.2, 3.4, 3.9, 2.4, DOCK[1]])
    boxes.append([-0.4, 3.6, -0.6, 0.6, 5.0, 0.4, STALK[2]])
    boxes.append([-0.9, 4.6, -1.0, 1.1, 5.4, 0.8, LEAF[2]])
    # A dandelion-yellow flower head at one tip.
    boxes.append([4.4, 1.4, 0.6, 5.8, 2.6, 2.0, FLOWER])
    boxes.append([4.8, 2.6, 1.0, 5.4, 2.9, 1.6, FLOWER_DARK])
    boxes.sort(key=lambda b: b[1])
    # Drawn at icon size beside cut grass and nettle tops: a heap about 20 cm long.
    return [[round(v * SCALE, 2) for v in b[:6]] + [b[6]] for b in boxes]


SCALE = 1.7

BOXES = {
    "weeds": weeds(),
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
        others = ["cut_grass", "linseed_cake", "nettle_tops"]
        names = list(icons) + others
        sheet = Image.new("RGBA", (cell * len(names), cell + 24), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(names):
            img = icons[name] if name in icons else Image.open(os.path.join(ICON_DIR, name + ".png")).convert("RGBA")
            big = img.resize((cell - 32, cell - 32), Image.NEAREST)
            sheet.alpha_composite(big, (n * cell + 16, 8))
            d.text((n * cell + 12, cell - 4), name + (" (new)" if name in icons else ""), fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
