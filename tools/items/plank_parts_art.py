"""Art for the plank building parts (Block, 2026-12-27, question 95102 (a): planks
first; the look was approved by Block on the same day: "that looks better" after
he asked for a rougher, weathered plank).

The plank block, the plank floor (a quarter-height slab) and the wooden stairs
are made of the split planks players already make (`plank`). Their faces are
weathered boards: wide tone swings between boards, a silvery grey where the sun
has bleached them, coarse grain, checks along the grain, knots, rough end
joints and chipped board edges, and small round wooden pegs by each joint (no
nails: there is no iron yet).

It writes
  - the three inventory icons in `assets/textures/items/` (`plank_block`,
    `plank_floor`, `wooden_stairs`), drawn with the art generator's isometric
    box renderer; and
  - the ground models in `assets/models/voxel_items_planks.json` (boxes in
    metres, centred on x and z, base at y = 0).
With a third argument it also writes a preview sheet.

usage (from the repository root, needs Pillow):
  python3 tools/items/plank_parts_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for the new images.
The block faces `plank_block` and `plank_block_top` come from Material Maker
(`tools/materials/`, Block, 2026-12-28).
"""
import json
import os
import random
import sys

from PIL import Image, ImageDraw

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/plank_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_planks.json"


# Model colours (sRGB), weathered like the faces.
BOARDS = [(152, 128, 92), (140, 118, 86), (162, 136, 98), (132, 112, 82)]
GAP = (84, 68, 50)
PEG = (178, 150, 108)


def boards_x(y0, y1, x0, x1, z0, z1, n, seed):
    """n boards side by side along z, each running along x."""
    rnd = random.Random(seed)
    out = []
    w = (z1 - z0) / n
    for i in range(n):
        out.append([x0, y0, z0 + i * w + 0.35, x1, y1, z0 + (i + 1) * w - 0.35, rnd.choice(BOARDS)])
    return out


def boards_z(y0, y1, x0, x1, z0, z1, n, seed):
    """n boards side by side along x, each running along z."""
    rnd = random.Random(seed)
    out = []
    w = (x1 - x0) / n
    for i in range(n):
        out.append([x0 + i * w + 0.35, y0, z0, x0 + (i + 1) * w - 0.35, y1, z1, rnd.choice(BOARDS)])
    return out


def pegs(y, pts):
    return [[x - 0.6, y, z - 0.6, x + 0.6, y + 0.5, z + 0.6, PEG] for x, z in pts]


def plank_block():
    b = [[1.0, 0.0, 1.0, 39.0, 35.5, 35.0, GAP]]   # shadow between the courses, inside the boards' faces
    for j in range(6):
        y0, y1 = j * 6.0, j * 6.0 + 5.6
        b += boards_x(y0, y1, 0, 40, 0, 36, 2, 10 + j) if j % 2 == 0 else boards_z(y0, y1, 0, 40, 0, 36, 2, 10 + j)
    b += pegs(36.0, [(6, 6), (34, 6), (6, 30), (34, 30)])
    return b


def plank_floor():
    b = [[0.6, 0.0, 0.6, 39.4, 2.6, 35.4, GAP]]
    b += boards_x(0, 3.2, 0, 40, 0, 36, 3, 21)
    b += pegs(3.2, [(5, 6), (5, 18), (5, 30), (35, 6), (35, 18), (35, 30)])
    return b


def wooden_stairs():
    b = []
    # two stepped stringers either side, two treads on them, a riser under the top one
    for x0, x1 in ((0.0, 3.0), (37.0, 40.0)):
        b.append([x0, 0.0, 18.0, x1, 8.0, 36.0, BOARDS[3]])
        b.append([x0, 0.0, 0.0, x1, 16.0, 18.0, BOARDS[3]])
    b += boards_z(8.0, 10.5, 3, 37, 18, 36, 2, 31)    # the low tread
    b += boards_z(16.0, 18.5, 3, 37, 0, 18, 2, 32)    # the high tread
    b.append([3.0, 8.0, 17.0, 37.0, 16.0, 18.0, BOARDS[1]])   # the riser
    b += pegs(10.5, [(6, 22), (34, 22), (6, 32), (34, 32)]) + pegs(18.5, [(6, 4), (34, 4), (6, 14), (34, 14)])
    return b


MODELS = {"plank_block": plank_block(), "plank_floor": plank_floor(), "wooden_stairs": wooden_stairs()}


def finish(boxes, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
    return [[round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
             round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(b[6]) for b in boxes]


def main():
    icons = {}
    for name, boxes in MODELS.items():
        icons[name] = pv.render([(b[:6], b[6]) for b in boxes])
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
    out = {"_about": "Ground models of the plank building parts (tools/items/plank_parts_art.py)."}
    for name, boxes in MODELS.items():
        out[name] = finish(boxes)
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print("wrote icons and", len(MODELS), "ground models")
    if SHEET:
        cell = 256
        sheet = Image.new("RGBA", (cell * len(icons), cell + 24), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(icons):
            sheet.alpha_composite(icons[name].resize((cell - 32, cell - 32), Image.NEAREST).convert("RGBA"), (n * cell + 16, 8))
            d.text((n * cell + 12, cell - 4), name, fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
