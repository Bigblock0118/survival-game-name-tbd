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
  - the block faces `assets/textures/blocks/plank_block.png` (the side: boards
    laid in courses) and `plank_block_top.png` (the top and bottom: the boards
    run the other way), 64x64 and seamless;
  - the three inventory icons in `assets/textures/items/` (`plank_block`,
    `plank_floor`, `wooden_stairs`), drawn with the art generator's isometric
    box renderer; and
  - the ground models in `assets/models/voxel_items_planks.json` (boxes in
    metres, centred on x and z, base at y = 0).
With a third argument it also writes a preview sheet.

The faces follow Block's texture rules of 2026-12-28: each board has its own
tone and warmth, a lit top edge and a shaded bottom edge, seams and shadows
shift cooler instead of going black, and the alpha channel is height (255 the
block's outer surface, lower is deeper) for the block shader.

usage (from the repository root, needs numpy and Pillow):
  python3 tools/items/plank_parts_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files); `--faces` in its place redraws only the two block faces. Run `godot --headless --path . --import` afterwards for the new images.
The block faces' `.import` files are copied from a neighbour (importer "image").
"""
import json
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
FACES_ONLY = GEN == "--faces"
if not FACES_ONLY:
    sys.path.insert(0, GEN)
    _args = sys.argv
    sys.argv = [_args[0], "/tmp/plank_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
    import pottery_icons_voxel as pv   # noqa: E402
    sys.argv = _args

BLOCK_DIR = "assets/textures/blocks"
ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_planks.json"
WARM = np.array([172, 132, 84], float)
GREY = np.array([142, 128, 108], float)


def board_face(seed, boards=4, vertical=False, size=64):
    """A 64 px tile of weathered boards laid in `boards` rows."""
    rnd = random.Random(seed)
    n = np.random.RandomState(seed)
    img = np.zeros((size, size, 3), float)
    height = np.full((size, size), 240.0)
    bh = size // boards
    for b in range(boards):
        mix = rnd.uniform(0.2, 0.75)
        base = WARM * (1 - mix) + GREY * mix
        warmth = rnd.uniform(-5.0, 5.0)
        base = base + np.array([warmth, 0.0, -warmth])
        y0, y1 = b * bh, (b + 1) * bh
        img[y0:y1] = base * (1.0 + rnd.uniform(-0.11, 0.10))
        for _ in range(3):   # sun-bleached and damp patches along the board
            px, pl, py = rnd.randrange(0, size), rnd.randrange(10, 26), rnd.randrange(y0 + 1, y1 - 3)
            amp = rnd.uniform(-16, 12)
            for x in range(px, px + pl):
                img[py:py + rnd.randrange(2, 4), x % size] += amp
        for _ in range(9):   # coarse grain, some of it broken
            gy = rnd.randrange(y0 + 1, y1 - 1)
            amp = rnd.uniform(-24, -8) if rnd.random() < 0.8 else rnd.uniform(6, 12)
            x0, ln = rnd.randrange(0, size), rnd.randrange(10, 60)
            for x in range(x0, x0 + ln):
                if rnd.random() < 0.9:
                    img[gy, x % size] += amp
        if rnd.random() < 0.7:   # a check along the grain
            cy, cx, cl = rnd.randrange(y0 + 3, y1 - 3), rnd.randrange(0, size), rnd.randrange(8, 22)
            for x in range(cx, cx + cl):
                img[cy + (1 if (x // 5) % 2 else 0), x % size] -= (30, 30, 24)
                height[cy + (1 if (x // 5) % 2 else 0), x % size] = 190
        if rnd.random() < 0.6:   # a knot
            kx, ky = rnd.randrange(8, size - 8), rnd.randrange(y0 + 3, y1 - 3)
            for dx in range(-3, 4):
                for dy in range(-2, 3):
                    r = dx * dx + dy * dy * 2.4
                    if r <= 9:
                        img[ky + dy, (kx + dx) % size] -= (36, 36, 30) if r <= 3 else (18, 18, 14)
        jx = (b * 23 + seed * 11) % size   # a rough end joint, staggered per board
        img[y0:y1, jx] -= (32, 32, 26)
        img[y0:y1, (jx + 1) % size] += 8
        height[y0:y1, jx] = 150
        for nx in ((jx - 5) % size, (jx + 6) % size):   # wooden pegs: a pale end with a dark ring
            for ny in (y0 + 3, y1 - 6):
                for dx in range(-1, 3):
                    for dy in range(-1, 3):
                        ring = dx in (-1, 2) or dy in (-1, 2)
                        if ring and dx in (-1, 2) and dy in (-1, 2):
                            continue   # a round peg, not a square frame
                        img[ny + dy, (nx + dx) % size] += -17 if ring else 11
                        height[ny + dy, (nx + dx) % size] = 225 if ring else 252
        img[y0] += (17, 14, 8)       # the light catches the top edge
        img[y0 + 1] += (8, 6, 3)
        img[y1 - 2] -= (18, 18, 13)  # and the bottom edge lies in its own shade
        img[y1 - 1] = base * 0.45 + np.array([0.0, 1.0, 5.0])   # the gap between boards, chipped here and there
        height[y0] = 222
        height[y1 - 2] = 222
        height[y1 - 1] = 90
        for x in range(size):
            if rnd.random() < 0.2:
                img[y1 - 2, x] -= (14, 14, 10)
                height[y1 - 2, x] = 150
            if rnd.random() < 0.12:
                img[y0, x] -= (24, 22, 16)
    img += np.repeat(n.normal(0, 3.6, (size, size, 1)), 3, axis=2)
    rgba = np.dstack([np.clip(img, 12, 243), height])
    im = Image.fromarray(rgba.round().astype(np.uint8), "RGBA")
    return im.rotate(90) if vertical else im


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
    board_face(3).save(os.path.join(BLOCK_DIR, "plank_block.png"))
    board_face(5, vertical=True).save(os.path.join(BLOCK_DIR, "plank_block_top.png"))
    print("wrote block faces")
    if FACES_ONLY:
        return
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
