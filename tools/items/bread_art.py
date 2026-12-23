"""Chunky voxel art for bread (Block, question 2213: a clay oven and
sourdough bread; questions 2251 and 2252: dough rises on its own, from every
flour): a lump of dough rising on a board, risen dough, and a baked loaf with
a score across its crust, in grain, acorn (darker, denser) and cattail
(paler, denser) versions.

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

DOUGH = [(232, 216, 180), (220, 204, 166), (242, 228, 194)]
CRUST = [(168, 108, 56), (150, 94, 46), (184, 124, 66)]
SCORE = (222, 184, 124)
HOLE = (150, 136, 108)
BOARD = [(132, 96, 60), (120, 86, 52)]
ACORN_DOUGH = [(170, 134, 92), (156, 122, 82), (184, 148, 104)]
ACORN_CRUST = [(110, 72, 42), (96, 62, 36), (124, 82, 50)]
ACORN_SCORE = (176, 140, 98)
CATTAIL_DOUGH = [(226, 218, 190), (212, 204, 176), (236, 230, 204)]
CATTAIL_CRUST = [(176, 140, 92), (160, 126, 82), (190, 154, 104)]
CATTAIL_SCORE = (220, 204, 164)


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


def dough_on_board(cols=DOUGH):
    """A flat lump of fresh dough on a little board: it has yet to rise."""
    b = [[-7.0, 0.0, -5.0, 7.0, 1.0, 5.0, BOARD[0]], [-7.0, 0.0, -5.0, 7.0, 1.0, -4.0, BOARD[1]]]
    for x in dome(cols, 5.0, 2.6, 3):
        b.append([x[0], x[1] + 1.0, x[2], x[3], x[4] + 1.0, x[5], x[6]])
    return b


def risen(cols, r=6.6, h=7.0):
    return dome(cols, r, h, 5) + [[-2.0, h - 0.4, -1.4, -0.6, h + 0.2, 0.0, HOLE], [1.0, h - 0.6, 0.8, 2.2, h, 2.0, HOLE]]


def loaf(cols=CRUST, score=SCORE, r=7.0, h=6.0):
    """A round loaf; the gluten-free ones (acorn, cattail) rise less, so they are lower and flatter."""
    b = dome(cols, r, h, 5)
    b.append([-4.4, h - 0.4, -0.6, 4.4, h + 0.3, 0.6, score])   # the score across the top
    b.append([-0.6, h - 0.8, -3.0, 0.6, h - 0.1, -1.4, score])
    return b


BOXES = {
    "bread_dough": dough_on_board(),
    "risen_dough": risen(DOUGH),
    "sourdough_loaf": loaf(),
    "acorn_bread_dough": dough_on_board(ACORN_DOUGH),
    "acorn_risen_dough": risen(ACORN_DOUGH, 6.4, 5.2),
    "acorn_loaf": loaf(ACORN_CRUST, ACORN_SCORE, 7.0, 4.4),
    "cattail_bread_dough": dough_on_board(CATTAIL_DOUGH),
    "cattail_risen_dough": risen(CATTAIL_DOUGH, 6.4, 5.4),
    "cattail_loaf": loaf(CATTAIL_CRUST, CATTAIL_SCORE, 7.0, 4.6),
}
GONE = ["starter_mix", "sourdough_starter"]   # no starter (Block, question 2251)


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
    for name in GONE:
        data.pop(name, None)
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
