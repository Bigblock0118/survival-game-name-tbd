"""Voxel art for what the taiga gives (Block's biome list, number 4; first
draft, 2026-12-24): lingonberries, cloudberries and reindeer lichen.

The same method as tools/items/moor_art.py (whose Grid it borrows): from each
cell model this writes the 64x64 inventory icon, `assets/textures/items/<id>.png`,
and the ground model, `assets/models/voxel_items_taiga.json` (boxes in metres,
VoxelItems.VOXEL_TAIGA), so an item lying in the world is the model of its icon.

Run from the repository root: python3 -I tools/items/taiga_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from moor_art import Grid, _pick   # noqa: E402
from PIL import Image   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_taiga.json"

LING = [(186, 28, 34), (164, 20, 28), (206, 46, 48), (142, 16, 24)]
LING_LEAF = [(40, 82, 40), (34, 72, 36), (48, 94, 46)]
CLOUD = [(232, 150, 40), (220, 132, 30), (244, 172, 64), (206, 116, 26)]
CLOUD_SEPAL = [(118, 108, 58), (100, 94, 50)]
LICHEN = [(206, 210, 196), (190, 196, 182), (218, 222, 210), (176, 184, 170)]
LICHEN_TIP = [(160, 166, 150), (150, 156, 140)]


def _berry_pile(rnd, berries, leaf, n, size, leaves):
    g = Grid(0.012)
    for _ in range(n):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0, 5.0) ** 0.9
        x = round(math.cos(a) * r); z = round(math.sin(a) * r)
        y = 0
        while (x, y, z) in g.c:
            y += 1
        if y > 2:
            continue
        col = _pick(rnd, berries)
        for dx in range(size):
            for dz in range(size):
                g.put(x + dx, y, z + dz, col)
    for dx, dz in leaves:
        for i in range(3):
            g.put(dx + i, 0, dz, _pick(rnd, leaf))
            g.put(dx + i, 0, dz + (1 if i == 1 else 0), _pick(rnd, leaf))
    return g


def lingonberries():
    return _berry_pile(random.Random(4311), LING, LING_LEAF, 80, 1, ((5, 1), (-5, -3), (1, 5)))


def cloudberries():
    # Fewer, bigger berries (a cloudberry is a little raspberry of amber drupelets).
    rnd = random.Random(4312)
    g = Grid(0.012)
    spots = [(0, 0), (4, 1), (-3, 3), (1, -4), (-4, -2), (3, 4), (5, -3)]
    for k, (x0, z0) in enumerate(spots):
        y0 = 0 if k > 0 else 1
        for dx in range(-1, 2):
            for dz in range(-1, 2):
                for dy in range(0, 3):
                    if abs(dx) + abs(dz) + abs(dy - 1) < 3 and rnd.random() < 0.9:
                        g.put(x0 + dx, y0 + dy, z0 + dz, _pick(rnd, CLOUD))
        g.put(x0, y0 + 3, z0, _pick(rnd, CLOUD_SEPAL))
    return g


def reindeer_lichen():
    rnd = random.Random(4313)
    g = Grid(0.012)
    for _ in range(140):
        a = rnd.uniform(0, math.tau)
        r = 7.0 * math.sqrt(rnd.random())
        x = round(math.cos(a) * r); z = round(math.sin(a) * r * 0.7)
        h = int(4 * (1.0 - (r / 7.0) ** 2)) + rnd.randrange(0, 2)
        for y in range(h):
            g.put(x, y, z, _pick(rnd, LICHEN))
        g.put(x + rnd.choice((-1, 0, 1)), h, z, _pick(rnd, LICHEN_TIP))
    return g


MODELS = {"lingonberries": lingonberries, "cloudberries": cloudberries, "reindeer_lichen": reindeer_lichen}


def main():
    out = {"_about": "Box models of what the taiga gives, for those items lying in the world (VoxelItems). Each box: [x0, y0, z0, x1, y1, z1, r, g, b], metres, y up, base at 0. Made by tools/items/taiga_art.py with their icons; regenerate, don't hand-edit."}
    icons = []
    for name, fn in MODELS.items():
        g = fn()
        out[name] = g.boxes()
        icon = voxel_icons.render(g.cells(), lay=False)
        icon.save(os.path.join(ICON_DIR, name + ".png"))
        icons.append(icon)
        print(name, len(g.c), "cells,", len(out[name]), "boxes")
    with open(BOX_FILE, "w") as f:
        f.write("{\n")
        keys = list(out)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(out[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (len(icons) * 200, 200), (58, 46, 36, 255))
        for i, ic in enumerate(icons):
            big = ic.resize((192, 192), Image.NEAREST)
            sheet.alpha_composite(big, (i * 200 + 4, 4))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
