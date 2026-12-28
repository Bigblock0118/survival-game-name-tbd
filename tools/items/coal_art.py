"""Voxel art for coal (Block, 2026-12-28; docs/roadmap/coal-seams.md):
  coal  a few lumps of black coal broken from a seam: blocky, since coal splits along its
        cleat into near-square pieces, with bright glassy bands across them and a few glints
  coke  coal baked in the kiln: lighter, silvery grey lumps, rounded and full of dark pores

Each model is a grid of small cells, y up, lying on the ground, the size of its neighbours
(copper ore, the iron ores). From it this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn by
    tools/items/voxel_icons.py (the same three-quarter view as the other icons), and
  - the ground models, `assets/models/voxel_items_coal.json`: boxes in metres in the format of
    voxel_items.json (VoxelItems.VOXEL_COAL), so an item lying in the world is the model of its icon.

Run from the repository root: python3 -I tools/items/coal_art.py [ICON_DIR BOX_FILE]
Run `godot --headless --path . --import` afterwards for a new icon.
"""
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from moor_art import Grid   # noqa: E402

ICON_DIR = sys.argv[1] if len(sys.argv) > 2 else "assets/textures/items"
BOX_FILE = sys.argv[2] if len(sys.argv) > 2 else "assets/models/voxel_items_coal.json"
V = 0.015

DULL = [(44, 44, 48), (38, 38, 42), (50, 50, 55)]
BRIGHT = [(78, 80, 90), (70, 72, 82)]
GLINT = (128, 132, 146)
EDGE = (60, 62, 70)
COKE = [(126, 128, 132), (114, 116, 120), (138, 140, 144)]
COKE_PORE = [(62, 62, 66), (74, 74, 78)]
COKE_SHINE = (168, 170, 176)


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def block_lump(g, cx, cz, sx, sy, sz, rnd, seed):
    """A blocky lump: a box sx x sy x sz cells with its corners and some edge cells knocked off,
    banded along y like the seam it came from."""
    bands = [b for b in range(sy) if _h(b, seed, 3) % 3 == 0]
    for a in range(sx):
        for b in range(sy):
            for k in range(sz):
                ex = a in (0, sx - 1)
                ey = b == sy - 1
                ez = k in (0, sz - 1)
                if (ex and ez and (ey or _h(a, b, k, seed) % 2 == 0)) or (ey and (ex or ez) and _h(a, k, seed, 9) % 3 == 0):
                    continue   # chipped corners and edges
                gx, gz = cx + a - sx // 2, cz + k - sz // 2
                h = _h(gx, b, gz, seed)
                col = DULL[(_h(gx // 2, b, gz // 2, seed) >> 4) % 3]
                if b in bands:
                    col = BRIGHT[h % 2]
                if h % 23 == 0:
                    col = GLINT
                elif ey and (ex or ez):
                    col = EDGE
                g.put(gx, b, gz, col)


def coal(seed):
    """Three lumps lying together, about the size of a copper ore heap (some 23 cm across)."""
    rnd = random.Random(seed)
    g = Grid(V)
    for cx, cz, sx, sy, sz in [(-3, -2, 8, 6, 7), (4, -1, 6, 5, 6), (0, 5, 6, 4, 5)]:
        block_lump(g, cx, cz, sx, sy, sz, rnd, seed + cx * 7 + cz)
    return g


def coke_lump(g, cx, cz, rx, ry, rz, seed):
    """A rounded, knobbly lump of coke, base on the ground, pitted with pores."""
    n = int(max(rx, ry, rz)) + 1
    for a in range(-n, n + 1):
        for b in range(0, 2 * n + 1):
            for k in range(-n, n + 1):
                x, y, z = a + 0.5, b + 0.5 - ry, k + 0.5
                wob = 1.0 + 0.3 * (((_h(a // 2, b // 2, k // 2, seed) % 100) / 100.0) - 0.5)
                if (x / rx) ** 2 + (y / ry) ** 2 + (z / rz) ** 2 > wob:
                    continue
                gx, gz = cx + a, cz + k
                h = _h(gx, b, gz, seed)
                col = COKE[(_h(gx // 2, b // 2, gz // 2, seed) >> 4) % 3]
                if h % 4 == 0:
                    col = COKE_PORE[h % 2]
                elif h % 17 == 1:
                    col = COKE_SHINE
                g.put(gx, b, gz, col)


def coke(seed):
    """Three lumps of coke, the size of the coal heap."""
    g = Grid(V)
    for cx, cz, r in [(-3, -2, 3.8), (4, -1, 3.0), (0, 5, 2.7)]:
        coke_lump(g, cx, cz, r, r * 0.8, r * 0.9, seed + cx * 7 + cz)
    return g


MODELS = {"coal": lambda: coal(100601), "coke": lambda: coke(100602)}


def main():
    boxes = {"_about": "Ground models for coal and coke, from the same cells as their inventory icons (tools/items/coal_art.py). Merged over voxel_items.json by VoxelItems."}
    made = {}
    for key, fn in MODELS.items():
        g = fn()
        made[key] = g.cells()
        voxel_icons.render(made[key], size=64, ss=4, lay=False).save(os.path.join(ICON_DIR, key + ".png"))
        boxes[key] = g.boxes()
        print(key, len(made[key]["c"]), "cells,", len(boxes[key]), "boxes")
    with open(BOX_FILE, "w") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in boxes.items()) + "\n}\n")
    return made


if __name__ == "__main__":
    main()
