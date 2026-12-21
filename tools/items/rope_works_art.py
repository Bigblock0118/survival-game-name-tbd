"""Chunky voxel art for rope ladders, rope bridges and hoist pulleys (Block,
question 1560, 2026-12-21: rope gets haulers, pulleys, bridges and ladders).

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, lying on the ground as the item is carried and dropped. From them this
script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn with the
    art generator's isometric box renderer (`pottery_icons_voxel.py`), and
  - the ground models, `assets/models/voxel_items.json` entries in metres,
    centred on x and z with the base at y = 0, so an item lying in the world is
    the model of its icon.
The hung ladder (and, later, the bridge and the hoist) are drawn in the game
by their own voxel builders (LadderVoxels), in the same colours.

usage (from the repository root):
  python3 -I tools/items/rope_works_art.py GENERATOR_DIR [SHEET.png]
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
sys.argv = [_args[0], "/tmp/rope_works_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

# The same colours as LadderVoxels (keep the two in step).
ROPE = [(196, 168, 112), (176, 148, 96), (158, 130, 84)]
KNOT = [(150, 124, 80), (138, 112, 72)]
RUNG = [(150, 112, 74), (138, 102, 66), (160, 122, 82)]
PEG = [(120, 88, 56), (104, 76, 48)]


def rolled_ladder():
    """A rope ladder rolled for carrying: ten rungs stacked two deep, the two
    ropes wound over the ends, the peg tucked in and a tie round the middle."""
    r = random.Random(1560)
    boxes = []
    half = 24.0
    for i in range(10):
        row, col = divmod(i, 5)
        z = (col - 2) * 4.2 + r.uniform(-0.3, 0.3)
        y = row * 3.6
        dx = r.uniform(-1.2, 1.2)
        boxes.append([-half + dx, y, z - 1.6, half + dx, y + 3.2, z + 1.6, r.choice(RUNG)])
    for x in (-half + 3.0, half - 3.0):
        # the rope wound round the bundle's ends: top, bottom and both sides
        boxes.append([x - 1.4, 7.2, -11.5, x + 1.4, 9.2, 11.5, ROPE[0]])
        boxes.append([x - 1.4, -0.4, -11.5, x + 1.4, 1.2, 11.5, ROPE[2]])
        for z in (-11.8, 10.2):
            boxes.append([x - 1.4, 0.0, z, x + 1.4, 9.0, z + 1.6, ROPE[1]])
        for y in (2.0, 5.0):   # knots where the rungs are tied
            boxes.append([x - 2.0, y, -12.4, x + 2.0, y + 2.2, -10.6, KNOT[0]])
    for x in (-20.0, 20.0):   # the last length lies unrolled on the ground, rungs across it
        boxes.append([x - 1.3, 0.0, 10.0, x + 1.3, 2.2, 31.0, ROPE[0]])
    for z in (17.0, 27.0):
        boxes.append([-23.0, 0.0, z - 1.6, 23.0, 2.6, z + 1.6, r.choice(RUNG)])
        for x in (-20.0, 20.0):
            boxes.append([x - 2.0, 0.0, z - 2.2, x + 2.0, 3.2, z + 2.2, KNOT[0]])
    boxes.append([-2.0, 7.0, -12.0, 2.0, 9.6, 12.0, KNOT[1]])        # tie round the middle
    boxes.append([half - 2.0, 7.2, -3.0, half + 9.0, 9.4, -0.6, PEG[0]])   # the peg tucked under the rope
    boxes.append([half + 7.0, 7.0, -3.4, half + 9.6, 9.8, -0.2, PEG[1]])
    return boxes


BOXES = {
    "rope_ladder": rolled_ladder(),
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
