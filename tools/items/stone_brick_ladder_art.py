"""Art for the cut-stone block, the fired-brick block and the wooden ladder
(Block, 2026-12-27, question 95101 option B: "A plus more parts").

  - The cut-stone block's faces are dressed ashlar: four courses of squared
    stones with staggered joints, fine tooling from the chisel and small chipped
    edges, in grey-tan stone (`assets/textures/blocks/stone_block.png`, side and
    top and bottom alike, 64x64 and seamless).
  - The fired-brick block reuses the faces the brick wall already has
    (`brick_wall_side` and `brick_wall_top`), so only its icon and ground model
    are drawn here.
  - The wooden ladder is two pole rails with rungs pegged through them.
It writes the faces, the three inventory icons in `assets/textures/items/`
(`stone_block`, `brick_block`, `wooden_ladder`) and the ground models in
`assets/models/voxel_items_stone_brick_ladder.json` (boxes in metres, centred on
x and z, base at y = 0). With a third argument it also writes a preview sheet.

usage (from the repository root, needs numpy and Pillow):
  python3 tools/items/stone_brick_ladder_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for the new images.
"""
import json
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/stone_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args

BLOCK_DIR = "assets/textures/blocks"
ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_stone_brick_ladder.json"
STONE_TONES = [(166, 160, 146), (150, 146, 134), (176, 168, 150), (140, 136, 126), (158, 152, 138)]


def stone_face(seed, size=64):
    """A 64 px tile of dressed stone in four courses, joints staggered and seamless."""
    rnd = random.Random(seed)
    n = np.random.RandomState(seed)
    img = np.zeros((size, size, 3), float)
    ch = size // 4
    for c in range(4):
        y0, y1 = c * ch, (c + 1) * ch
        cuts = [(c * 19 + seed * 7) % size]   # stones of 22 to 42 px, wrapping round
        while cuts[-1] - cuts[0] < size - 22:
            cuts.append(cuts[-1] + rnd.randrange(22, 34))
        cuts[-1] = cuts[0] + size
        for a, b in zip(cuts, cuts[1:]):
            tone = np.array(rnd.choice(STONE_TONES), float) * (1.0 + rnd.uniform(-0.06, 0.06))
            for x in range(a, b):
                img[y0:y1, x % size] = tone
            for _ in range(7):   # chisel tooling: short slanted strokes
                tx, ty = rnd.randrange(a + 2, max(a + 3, b - 8)), rnd.randrange(y0 + 2, y1 - 3)
                for k in range(rnd.randrange(4, 8)):
                    if ty + k // 3 < y1 - 1:
                        img[ty + k // 3, (tx + k) % size] += rnd.uniform(-14, -6)
            if rnd.random() < 0.6:   # a darker mineral vein or stain
                vy = rnd.randrange(y0 + 3, y1 - 3)
                for x in range(a + 2, b - 2):
                    if rnd.random() < 0.8:
                        img[vy + (1 if (x // 6) % 2 else 0), x % size] -= 12
            for x in range(a, b):   # the joint: a thin dark line, lit on its right edge
                if x == a:
                    img[y0:y1, x % size] *= 0.55
                if x == a + 1:
                    img[y0:y1, x % size] *= 1.06
            for _ in range(2):   # chipped corners
                cx = a + rnd.choice((1, 2, b - a - 3))
                cy = y0 + rnd.choice((1, y1 - y0 - 3))
                for dx in range(3):
                    for dy in range(2):
                        img[cy + dy, (cx + dx) % size] *= 0.78
        img[y1 - 1] *= 0.5   # the bed joint under each course
        img[y0] *= 1.05
    img += n.normal(0, 3.6, img.shape)
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")


GAP = (92, 88, 80)
BRICKS = [(206, 164, 122), (192, 150, 110), (214, 176, 134), (184, 142, 104)]   # the buff of the brick wall's faces
MORTAR = (190, 184, 170)
POLE = [(170, 132, 90), (158, 120, 80), (180, 142, 98)]
RUNG = (150, 112, 74)
PEG = (196, 168, 124)


def stone_block():
    rnd = random.Random(4)
    b = [[0.8, 0.0, 0.8, 39.2, 35.0, 35.2, GAP]]
    for j in range(4):
        y0, y1 = j * 9.0, j * 9.0 + 8.6
        x = -float(rnd.randrange(0, 14)) if j % 2 else 0.0
        cuts = [0.0] + ([13.0 + rnd.randrange(0, 6)] if j % 2 else [19.0 + rnd.randrange(-3, 4)]) + [40.0]
        for a, c in zip(cuts, cuts[1:]):
            b.append([a + 0.3, y0, 0.0, c - 0.3, y1, 36.0, rnd.choice(STONE_TONES)])
    return b


def brick_block():
    rnd = random.Random(8)
    b = [[1.2, 0.3, 1.2, 38.8, 28.6, 34.8, MORTAR]]   # inside the bricks' faces, so joints show mortar
    for j in range(6):
        y0, y1 = j * 5.0, j * 5.0 + 4.4
        for r in range(2):   # two rows of bricks front to back, joints crossed course by course
            z0, z1 = r * 18.0 + 0.3, r * 18.0 + 17.6
            cuts = [0.0, 9.5, 29.5, 40.0] if (j + r) % 2 else [0.0, 19.5, 40.0]
            for a, c in zip(cuts, cuts[1:]):
                if c - a < 4:
                    continue
                b.append([a + 0.5, y0, z0, c - 0.5, y1, z1, rnd.choice(BRICKS)])
    return b


def wooden_ladder():
    b = []
    for z in (4.0, 30.0):   # the rails: two poles lying side by side, a hand's width thick
        b.append([0.0, 0.0, z, 90.0, 3.6, z + 3.6, POLE[0 if z < 10 else 1]])
    for i in range(7):   # rungs across both rails, a peg end showing at each rail
        x = 6.0 + i * 13.0
        b.append([x, 0.6, 2.0, x + 3.0, 3.0, 36.0, RUNG])
        for z in (3.4, 33.0):
            b.append([x + 0.6, 3.6, z, x + 2.4, 4.1, z + 1.8, PEG])
    return b


MODELS = {"stone_block": stone_block(), "brick_block": brick_block(), "wooden_ladder": wooden_ladder()}


def finish(boxes, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
    return [[round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
             round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(b[6]) for b in boxes]


def main():
    stone_face(3).save(os.path.join(BLOCK_DIR, "stone_block.png"))
    print("wrote block face")
    icons = {}
    for name, boxes in MODELS.items():
        icons[name] = pv.render([(b[:6], b[6]) for b in boxes])
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
    out = {"_about": "Ground models of the cut-stone block, fired-brick block and wooden ladder (tools/items/stone_brick_ladder_art.py)."}
    for name, boxes in MODELS.items():
        out[name] = finish(boxes)
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print("wrote icons and", len(MODELS), "ground models")
    if SHEET:
        cell = 256
        face = stone_face(3).resize((cell - 32, cell - 32), Image.NEAREST).convert("RGBA")
        brick = Image.open(os.path.join(BLOCK_DIR, "brick_wall_side.png")).resize((cell - 32, cell - 32), Image.NEAREST).convert("RGBA")
        sheet = Image.new("RGBA", (cell * 4, cell * 2 + 24), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(icons):
            sheet.alpha_composite(icons[name].resize((cell - 32, cell - 32), Image.NEAREST).convert("RGBA"), (n * cell + 16, 8))
            d.text((n * cell + 12, cell - 4), name, fill=(230, 226, 214, 255))
        sheet.alpha_composite(face, (16, cell + 24))
        d.text((12, cell * 2 + 8), "stone_block face (new)", fill=(230, 226, 214, 255))
        sheet.alpha_composite(brick, (cell + 16, cell + 24))
        d.text((cell + 12, cell * 2 + 8), "brick_wall_side (existing, reused)", fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
