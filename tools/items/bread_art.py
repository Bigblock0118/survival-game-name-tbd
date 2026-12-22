"""Chunky voxel art for sourdough and bread (Block, question 2213: a clay
oven and sourdough bread): flour and water souring in a small wooden bowl,
a bubbling sourdough starter, a lump of sourdough rising, risen dough, and
a baked loaf with a score across its crust.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, standing on the ground. From them this script writes the 64x64 inventory
icons (`assets/textures/items/<id>.png`, drawn with the art generator's
isometric box renderer) and the ground models (`assets/models/voxel_items.json`,
metres, centred on x and z with the base at y = 0).

usage (from the repository root):
  python3 -I tools/items/bread_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import os
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/bread_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

BOWL = [(150, 108, 66), (134, 94, 56), (166, 122, 76)]
PASTE = [(228, 220, 196), (214, 206, 182)]
STARTER = [(222, 208, 172), (204, 190, 154), (238, 228, 198)]
DOUGH = [(232, 216, 180), (220, 204, 166), (242, 228, 194)]
CRUST = [(168, 108, 56), (150, 94, 46), (184, 124, 66)]
SCORE = (222, 184, 124)
HOLE = (150, 136, 108)
BOARD = [(132, 96, 60), (120, 86, 52)]


def bowl(fill, level, bubbles=False):
    """A small carved wooden bowl, filled to `level` cm with paste."""
    b = [[-3.0, 0.0, -3.0, 3.0, 1.0, 3.0, BOWL[1]],
         [-4.6, 1.0, -4.6, 4.6, 2.0, 4.6, BOWL[0]],
         [-5.6, 2.0, -5.6, 5.6, 4.6, -4.4, BOWL[0]], [-5.6, 2.0, 4.4, 5.6, 4.6, 5.6, BOWL[2]],
         [-5.6, 2.0, -4.4, -4.4, 4.6, 4.4, BOWL[2]], [4.4, 2.0, -4.4, 5.6, 4.6, 4.4, BOWL[0]],
         [-4.4, 2.0, -4.4, 4.4, level, 4.4, fill[0]]]
    if bubbles:
        for (x, z, s) in [(-2.4, -1.6, 1.2), (1.2, -2.6, 1.0), (2.2, 1.4, 1.4), (-1.0, 2.0, 1.0), (0.2, -0.2, 1.6)]:
            b.append([x - s / 2, level, z - s / 2, x + s / 2, level + 0.6, z + s / 2, fill[2]])
            b.append([x - s / 4, level + 0.6, z - s / 4, x + s / 4, level + 0.7, z + s / 4, HOLE])   # a popped bubble
        b.append([-3.6, level, -0.6, -1.6, level + 0.4, 0.8, fill[1]])
    return b


def dome(cols, r, h, steps=4):
    """A round lump built of stacked square slabs, each crossed with a narrower one to round its corners."""
    b = []
    for i in range(steps):
        t = i / steps
        rr = r * (1.0 - t * t) ** 0.5 if i else r
        y0 = h * t
        y1 = h * (i + 1) / steps
        c = cols[i % len(cols)]
        b.append([-rr, y0, -(rr * 0.65), rr, y1, rr * 0.65, c])
        b.append([-(rr * 0.65), y0, -rr, rr * 0.65, y1, rr, c])
    return b


def dough_on_board():
    """A flat, dense lump of fresh sourdough on a little board: it has yet to rise."""
    b = [[-7.0, 0.0, -5.0, 7.0, 1.0, 5.0, BOARD[0]], [-7.0, 0.0, -5.0, 7.0, 1.0, -4.0, BOARD[1]]]
    for x in dome(DOUGH, 5.0, 2.6, 3):
        b.append([x[0], x[1] + 1.0, x[2], x[3], x[4] + 1.0, x[5], x[6]])
    return b


def loaf():
    b = dome(CRUST, 7.0, 6.0, 5)
    b.append([-4.4, 5.6, -0.6, 4.4, 6.3, 0.6, SCORE])   # the score across the top
    b.append([-0.6, 5.2, -3.0, 0.6, 5.9, -1.4, SCORE])
    return b


BOXES = {
    "starter_mix": bowl(PASTE, 3.6),
    "sourdough_starter": bowl(STARTER, 4.0, True),
    "bread_dough": dough_on_board(),
    "risen_dough": dome(DOUGH, 6.6, 7.0, 5) + [[-2.0, 6.6, -1.4, -0.6, 7.2, 0.0, HOLE], [1.0, 6.4, 0.8, 2.2, 7.0, 2.0, HOLE]],
    "sourdough_loaf": loaf(),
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
