"""Art for what crab apples and wild cherries become (Block, question 3441 (b),
2026-12-24: drying on the rack, the press, juice then wine, and stewing):

    python3 tools/items/fruit_uses_art.py [SHEET.png]

  crab_apples_dried   dried crab apple rings, pale gold with a brown rim and
                      the core hole, lying overlapped
  cherries_dried      wrinkled dark cherries, shrunk and nearly black
  crab_apples_stewed  soft golden-brown pieces of stewed apple, slumped
  cherries_stewed     soft dark red stewed cherries in their glossy juice
  crab_apple_mash     a mound of coarse pale yellow-green pulp, red-cheeked skin
                      and pips through it
  cherry_mash         a dark red mound with pale cherry stones showing
  apple_pomace        the pressed cake left after squeezing: drier, browner,
                      skins and pips
  cherry_pulp         skins and cherry stones left after squeezing

Each model is a set of voxels, made the way tools/items/wildwood_items.py makes
the fruit. From them this writes the 64 px inventory icon
(tools/items/voxel_icons.py) and the ground model, one line each in
assets/models/voxel_items_more.json, so the item lying in the world is the
model of its icon. Run tools/ground/write_ground_spots.gd afterwards.
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402
from wildwood_items import TEX, ball, put, to_boxes, to_cells, write_more  # noqa: E402

RING = [(224, 196, 120), (232, 206, 134), (214, 184, 108)]
RING_RIM = [(150, 104, 52), (166, 118, 60)]
RING_FLUSH = [(170, 80, 50), (156, 70, 44)]
DRIED_CHERRY = [(64, 14, 22), (78, 18, 26), (52, 10, 18)]
DRIED_CHERRY_HI = [(112, 34, 40), (98, 28, 34)]
STEWED_APPLE = [(196, 140, 62), (210, 156, 74), (182, 126, 54)]
STEWED_APPLE_HI = [(232, 186, 104), (224, 176, 92)]
STEWED_CHERRY = [(120, 16, 34), (138, 22, 40), (104, 12, 30)]
SYRUP = [(92, 12, 28), (84, 10, 24)]
SHINE = (210, 120, 120)
APPLE_MASH = [(196, 192, 104), (184, 180, 92), (206, 200, 116), (176, 168, 84)]
APPLE_SKIN = [(176, 186, 70), (196, 96, 52)]
PIP = [(70, 44, 26), (60, 36, 20)]
POMACE = [(156, 128, 70), (142, 114, 60), (168, 140, 80), (130, 104, 54)]
CHERRY_MASH = [(118, 18, 34), (134, 24, 40), (100, 14, 30), (146, 34, 48)]
STONE = [(222, 204, 170), (208, 188, 152)]
CHERRY_SKIN = [(84, 14, 26), (70, 10, 22), (96, 20, 30)]


def mound(cells, r, cx, cz, rx, rz, h, cols, specks=(), speck_p=0.0):
    """A low heap: a squashed dome `h` voxels high, with specks of other colours through it."""
    for x in range(-int(rx) - 1, int(rx) + 2):
        for z in range(-int(rz) - 1, int(rz) + 2):
            d = (x / rx) ** 2 + (z / rz) ** 2
            if d > 1.0:
                continue
            top = int(round(h * (1.0 - d) ** 0.7 + r.uniform(-0.6, 0.6)))
            for y in range(0, max(top, 0) + 1):
                col = r.choice(cols)
                if specks and r.random() < speck_p:
                    col = r.choice(specks)
                put(cells, cx + x, y, cz + z, col)


def ring(cells, r, cx, cz, y, outer=4.6, inner=1.4, flush=False):
    """One dried apple ring lying flat: pale flesh, a brown rim, a hole at the core."""
    n = int(math.ceil(outer))
    for x in range(-n, n + 1):
        for z in range(-n, n + 1):
            d = math.sqrt(x * x + z * z)
            if d > outer or d < inner:
                continue
            col = r.choice(RING)
            if d > outer - 1.0:
                col = r.choice(RING_FLUSH) if flush and x - z > 0 else r.choice(RING_RIM)
            elif d < inner + 0.8 and r.random() < 0.5:
                col = r.choice(RING_RIM)   # the browned edge round the core
            put(cells, cx + x, y, cz + z, col)


def crab_apples_dried():
    r = random.Random(61)
    cells = {}
    ring(cells, r, 6, 6, 0, flush=True)
    ring(cells, r, 15, 8, 0)
    ring(cells, r, 9, 14, 1, flush=True)   # laid over the first two
    ring(cells, r, 18, 16, 0, flush=True)
    return cells, 0.005


def wrinkled(cells, r, cx, cz, rad, cols, hi):
    """A shrunk fruit: a ball with dents taken out of it and a few lit ridges."""
    tmp = {}
    ball(tmp, r, 0, 0, rad, cols)
    for (x, y, z), c in tmp.items():
        if r.random() < 0.16 and y > 0:
            continue   # a dent
        if r.random() < 0.18:
            c = r.choice(hi)
        put(cells, cx + x, y, cz + z, c)


def cherries_dried():
    r = random.Random(63)
    cells = {}
    for cx, cz in ((3, 3), (8, 2), (13, 4), (5, 8), (10, 8), (15, 9), (3, 13), (8, 13), (13, 14), (17, 4)):
        wrinkled(cells, r, cx, cz, 1.8, DRIED_CHERRY, DRIED_CHERRY_HI)
    return cells, 0.004


def crab_apples_stewed():
    r = random.Random(65)
    cells = {}
    mound(cells, r, 10, 9, 9.0, 7.5, 2.4, STEWED_APPLE, STEWED_APPLE_HI, 0.2)
    # Soft pieces still holding their shape on top, and a skin curl or two.
    for cx, cz in ((6, 7), (12, 6), (9, 11), (14, 11)):
        for dx in range(3):
            for dz in range(2):
                put(cells, cx + dx, 3, cz + dz, r.choice(STEWED_APPLE_HI))
    for x in (4, 5, 6):
        put(cells, x, 3, 12, r.choice(RING_FLUSH))
    return cells, 0.005


def cherries_stewed():
    r = random.Random(67)
    cells = {}
    mound(cells, r, 10, 9, 9.0, 7.5, 1.4, SYRUP)
    for cx, cz in ((5, 6), (9, 5), (14, 6), (6, 11), (11, 10), (15, 11), (9, 14)):
        ball(cells, r, cx, cz, 1.8, STEWED_CHERRY, None, SHINE, y0=1)
    return cells, 0.004


def crab_apple_mash():
    r = random.Random(69)
    cells = {}
    mound(cells, r, 10, 9, 9.5, 8.0, 4.0, APPLE_MASH, APPLE_SKIN + PIP, 0.14)
    return cells, 0.005


def cherry_mash():
    r = random.Random(71)
    cells = {}
    mound(cells, r, 10, 9, 9.5, 8.0, 4.0, CHERRY_MASH, STONE, 0.1)
    return cells, 0.005


def apple_pomace():
    r = random.Random(73)
    cells = {}
    mound(cells, r, 10, 9, 8.5, 7.0, 3.0, POMACE, APPLE_SKIN + PIP, 0.18)
    return cells, 0.005


def cherry_pulp():
    r = random.Random(75)
    cells = {}
    mound(cells, r, 10, 9, 8.5, 7.0, 2.0, CHERRY_SKIN)
    # The stones, pale and whole, sitting in and on the skins.
    for cx, cz in ((5, 6), (9, 5), (13, 7), (7, 10), (11, 11), (15, 10), (8, 14), (12, 3)):
        put(cells, cx, 2, cz, r.choice(STONE))
        put(cells, cx + 1, 2, cz, r.choice(STONE))
        put(cells, cx, 3, cz, STONE[0])
    return cells, 0.004


MODELS = (
    ("crab_apples_dried", crab_apples_dried), ("cherries_dried", cherries_dried),
    ("crab_apples_stewed", crab_apples_stewed), ("cherries_stewed", cherries_stewed),
    ("crab_apple_mash", crab_apple_mash), ("cherry_mash", cherry_mash),
    ("apple_pomace", apple_pomace), ("cherry_pulp", cherry_pulp),
)


def main():
    icons = {}
    models = {}
    for name, fn in MODELS:
        cells, v = fn()
        icons[name] = voxel_icons.render(to_cells(cells, v), lay=False, pitch=math.radians(38))
        icons[name].save(os.path.join(TEX, "items", name + ".png"))
        models[name] = to_boxes(cells, v)
        print("wrote", name, len(cells), "voxels,", len(models[name]), "boxes")
    write_more(models)
    if len(sys.argv) > 1:
        cell = 256
        cols = 4
        rows = (len(icons) + cols - 1) // cols
        sheet = Image.new("RGBA", (cell * cols, (cell + 30) * rows), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(icons):
            x0 = (n % cols) * cell
            y0 = (n // cols) * (cell + 30)
            sheet.alpha_composite(icons[name].resize((cell - 32, cell - 32), Image.NEAREST), (x0 + 16, y0 + 8))
            d.text((x0 + 14, y0 + cell + 4), name, fill=(230, 226, 214, 255))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
