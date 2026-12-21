"""Chunky voxel art for flax seed (asked for by Block, 2026-12-21: question 1494,
flax sown and grown in plots) and, with the juice press follow-up, linseed.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, lying on the ground. From them this script writes the 64x64 inventory icons
(`assets/textures/items/<id>.png`, drawn with the art generator's isometric box
renderer) and the ground models (`assets/models/voxel_items.json`, metres,
centred on x and z with the base at y = 0).

usage (from the repository root):
  python3 -I tools/items/flax_art.py GENERATOR_DIR [SHEET.png]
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
sys.argv = [_args[0], "/tmp/flax_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

SEED = [(112, 66, 30), (92, 52, 22), (134, 84, 40)]
GLOSS = (168, 112, 58)


def seeds(seed, n, radius, size, cols, gloss_every=5):
    """n flat, glossy seeds (size cm long, a third as wide) heaped in a low pile."""
    r = random.Random(seed)
    boxes = []
    for i in range(n):
        a = r.uniform(0, 6.2832)
        d = radius * (r.random() ** 0.9)
        x = d * math.cos(a)
        z = d * math.sin(a) * 0.8
        h = 0.5 * (radius - d) * 0.45
        s = size * r.uniform(0.9, 1.1)
        w = s * 0.55
        col = GLOSS if i % gloss_every == 0 else r.choice(cols)
        if r.random() < 0.5:
            boxes.append([round(x - s / 2, 2), round(h, 2), round(z - w / 2, 2), round(x + s / 2, 2), round(h + w * 0.6, 2), round(z + w / 2, 2), col])
        else:
            boxes.append([round(x - w / 2, 2), round(h, 2), round(z - s / 2, 2), round(x + w / 2, 2), round(h + w * 0.6, 2), round(z + s / 2, 2), col])
    boxes.sort(key=lambda b: b[1])
    return boxes


CAKE = [(88, 54, 30), (72, 44, 24), (104, 66, 36)]


def cake():
    """A pressed seed cake: a flat slab, its top and edges flecked with whole seeds."""
    r = random.Random(33)
    boxes = [[-3.6, 0.0, -2.6, 3.6, 1.2, 2.6, CAKE[0]], [-3.2, 1.2, -2.2, 3.2, 1.6, 2.2, CAKE[1]]]
    for _ in range(14):
        x = r.uniform(-3.0, 2.6)
        z = r.uniform(-2.0, 1.8)
        boxes.append([round(x, 2), 1.6, round(z, 2), round(x + 0.8, 2), 1.9, round(z + 0.5, 2), r.choice([SEED[0], SEED[2], CAKE[2]])])
    return boxes


BOXES = {
    "flax_seed": seeds(21, 34, 4.4, 1.5, SEED),
    "linseed_cake": cake(),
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
