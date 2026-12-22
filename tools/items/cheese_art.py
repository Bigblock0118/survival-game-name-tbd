"""Chunky voxel art for curds and cheese (Block, question 420: milk sours,
then curds and cheese are the way to keep it): fresh curds in a heap on a
scrap of cloth, a young cheese, a hard cheese with a wedge cut out and a
smoked cheese with a dark rind.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, standing on the ground. From them this script writes the 64x64 inventory
icons (`assets/textures/items/<id>.png`, drawn with the art generator's
isometric box renderer) and the ground models (`assets/models/voxel_items.json`,
metres, centred on x and z with the base at y = 0).

usage (from the repository root):
  python3 -I tools/items/cheese_art.py GENERATOR_DIR [SHEET.png]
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
sys.argv = [_args[0], "/tmp/cheese_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

CLOTH = [(214, 204, 178), (198, 188, 162)]
CURD = [(240, 236, 220), (226, 220, 200), (250, 248, 236)]
YOUNG = [(240, 230, 196), (226, 214, 176), (248, 240, 212)]
HARD_RIND = [(206, 160, 82), (188, 142, 68), (220, 176, 96)]
HARD_IN = [(236, 204, 120), (226, 192, 108)]
SMOKE_RIND = [(150, 94, 44), (128, 78, 36), (168, 110, 54)]
SMOKE_IN = [(226, 190, 116), (214, 178, 104)]


def curds():
    """A heap of soft white lumps on a cloth scrap."""
    rnd = random.Random(7)
    b = [[-5.0, 0.0, -4.6, 5.0, 0.4, 4.6, CLOTH[0]], [-4.4, 0.0, 4.6, -1.0, 0.4, 5.4, CLOTH[1]]]
    for (x, z, s, h) in [(-2.6, -1.8, 2.4, 2.0), (0.2, -2.2, 2.6, 2.2), (2.2, 0.2, 2.2, 1.8), (-1.8, 1.0, 2.6, 2.4),
                         (0.6, 1.4, 2.2, 2.0), (-0.6, -0.4, 2.8, 3.4), (1.0, -0.6, 1.8, 2.8), (-2.8, 0.2, 1.6, 1.6)]:
        c = CURD[rnd.randrange(3)]
        b.append([x - s / 2, 0.4, z - s / 2, x + s / 2, 0.4 + h, z + s / 2, c])
    b.append([-0.8, 3.4, -1.0, 0.6, 4.0, 0.4, CURD[2]])
    return b


def wheel(rind, r=4.6, h=3.2):
    """A squat round cheese built of stacked boxes: two crossed slabs, the corners filled, a domed top."""
    return [[-r, 0.0, -(r - 1.6), r, h, r - 1.6, rind[0]],
            [-(r - 1.6), 0.0, -r, r - 1.6, h, r, rind[0]],
            [-(r - 0.8), 0.0, -(r - 0.8), r - 0.8, h, r - 0.8, rind[1]],
            [-(r - 1.4), h, -(r - 1.4), r - 1.4, h + 0.3, r - 1.4, rind[2]]]


def cut_wheel(rind, inside, r=4.6, h=3.2):
    """A wheel with its front right quarter cut away, the cut faces showing the paste."""
    b = []
    b.append([-r, 0.0, -(r - 1.6), 0.0, h, r - 1.6, rind[0]])
    b.append([-(r - 1.6), 0.0, -r, r - 1.6, h, 0.0, rind[0]])
    b.append([0.0, 0.0, -(r - 1.6), r, h, 0.0, rind[0]])
    b.append([-(r - 1.6), 0.0, 0.0, 0.0, h, r, rind[0]])
    b.append([-(r - 0.8), 0.0, -(r - 0.8), 0.0, h, r - 0.8, rind[1]])
    b.append([0.0, 0.0, -(r - 0.8), r - 0.8, h, 0.0, rind[1]])
    b.append([-(r - 1.4), h, -(r - 1.4), 0.0, h + 0.3, r - 1.4, rind[2]])
    b.append([0.0, h, -(r - 1.4), r - 1.4, h + 0.3, 0.0, rind[2]])
    # the cut faces: paste just inside the cut planes
    b.append([0.0, 0.0, -0.01, r - 0.9, h - 0.1, 0.6, inside[0]])
    b.append([-0.01, 0.0, 0.0, 0.6, h - 0.1, r - 0.9, inside[1]])
    # the cut wedge lying beside it
    b.append([r + 0.6, 0.0, 0.4, r + 3.6, h - 0.4, 1.4, rind[1]])
    b.append([r + 0.6, 0.0, 1.4, r + 3.6, h - 0.4, 3.6, inside[0]])
    return b


BOXES = {
    "fresh_curds": curds(),
    "young_cheese": wheel(YOUNG, r=4.0, h=2.8),
    "hard_cheese": cut_wheel(HARD_RIND, HARD_IN),
    "smoked_cheese": cut_wheel(SMOKE_RIND, SMOKE_IN),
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
