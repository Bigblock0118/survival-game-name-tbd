"""Voxel art for the iron ores and slate (Block, 2026-12-27; docs/roadmap/iron-ore-and-slate.md):
  hematite_ore  hard red-grey ironstone lumps, banded with brighter red and flecked with
                steel-grey grains that catch the light
  limonite_ore  soft, rusty brown ore lumps, pitted, with yellow-ochre patches
  slate_rubble  thin, flat shards of dark blue-grey slate
  slate_slab    one thin, even slab split from slate, its edges a little chipped

Each model is a grid of small cells, y up, lying on the ground, the size of its neighbour
(copper ore, shale rubble, shale slab). From them this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn by
    tools/items/voxel_icons.py (the same three-quarter view as the other icons), and
  - the ground models, `assets/models/voxel_items_iron_slate.json`: boxes in metres in the
    format of voxel_items.json (VoxelItems.VOXEL_IRON_SLATE), so an item lying in the world
    is the model of its icon.

Run from the repository root: python3 -I tools/items/iron_slate_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from moor_art import Grid   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_iron_slate.json"
V = 0.015

HEM = [(118, 70, 62), (106, 62, 56), (128, 78, 68)]
HEM_RED = [(148, 60, 46), (136, 54, 42)]
HEM_STEEL = (86, 86, 94)
HEM_GLINT = (168, 166, 172)
LIM = [(136, 76, 44), (122, 68, 40), (148, 86, 50)]
LIM_OCHRE = [(180, 128, 60), (166, 116, 54)]
LIM_PIT = (86, 54, 32)
SLATE = [(80, 86, 98), (72, 78, 90), (88, 94, 106)]
SLATE_EDGE = (106, 112, 124)
SLATE_LINE = (64, 70, 82)


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def lump(g, cx, cz, rx, ry, rz, rnd, look):
    """A rough, blocky lump of ore centred on (cx, cz) cells, base on the ground."""
    n = int(math.ceil(max(rx, ry, rz))) + 1
    tilt = rnd.uniform(-0.25, 0.25)
    for a in range(-n, n + 1):
        for b in range(0, 2 * n + 1):
            for k in range(-n, n + 1):
                x, y, z = a + 0.5, b + 0.5 - ry, k + 0.5
                wob = 1.0 + 0.18 * (((_h(a // 2, b // 2, k // 2, cx) % 100) / 100.0) - 0.5)
                if (x / rx) ** 2 + ((y + tilt * x) / ry) ** 2 + (z / rz) ** 2 > wob:
                    continue
                gx, gz = cx + a, cz + k
                h = _h(gx, b, gz, 7)
                if look == "hematite":
                    col = HEM[(_h(gx // 2, b // 2, gz // 2) >> 4) % 3]
                    if (b + (gx + gz) // 3) % 4 == 0:   # brighter red bands through the stone
                        col = HEM_RED[h % 2]
                    if h % 11 == 0:
                        col = HEM_STEEL
                    elif h % 29 == 0:
                        col = HEM_GLINT
                else:
                    col = LIM[(_h(gx // 2, b // 2, gz // 2) >> 4) % 3]
                    if (_h(gx // 3, b // 3, gz // 3, 5) % 5) == 0:   # ochre patches
                        col = LIM_OCHRE[h % 2]
                    if h % 13 == 0:
                        col = LIM_PIT
                g.put(gx, b, gz, col)


def ore(look, seed):
    """Three lumps lying together, the size of a copper ore heap (about 23 cm across)."""
    rnd = random.Random(seed)
    g = Grid(V)
    for cx, cz, r in [(-3, -2, 3.6), (3, -1, 3.0), (0, 4, 2.8)]:
        lump(g, cx, cz, r * rnd.uniform(0.95, 1.15), r * 0.72, r * rnd.uniform(0.85, 1.0), rnd, look)
    return g


def shard(g, cx, cz, rx, rz, ang, thick, rnd):
    """A thin, flat, angular shard of slate lying on the ground."""
    ca, sa = math.cos(ang), math.sin(ang)
    n = int(math.ceil(max(rx, rz))) + 1
    cut = rnd.uniform(-0.6, 0.6)
    for a in range(-n, n + 1):
        for k in range(-n, n + 1):
            u = (a * ca + k * sa) / rx
            w = (-a * sa + k * ca) / rz
            if abs(u) + abs(w) * 0.8 > 1.0 or u + cut * w > 0.85:   # a rough diamond with one edge split off
                continue
            for b in range(thick):
                edge = abs(u) + abs(w) * 0.8 > 0.78
                col = SLATE_EDGE if (edge and b == thick - 1) else SLATE[(_h(cx + a, b, cz + k) >> 3) % 3]
                if not edge and b == thick - 1 and (a + 2 * k) % 5 == 0:
                    col = SLATE_LINE
                g.put(cx + a, b, cz + k, col)


def rubble(seed):
    rnd = random.Random(seed)
    g = Grid(V)
    for cx, cz, rx, rz, ang, th in [(-5, -3, 4.2, 2.8, 0.3, 2), (4, -4, 3.6, 2.4, 1.2, 1), (-2, 4, 3.8, 2.2, -0.5, 2),
                                     (5, 3, 3.0, 2.0, 0.9, 1), (0, 0, 2.6, 1.8, 2.0, 1), (-7, 2, 2.4, 1.6, 1.6, 1)]:
        shard(g, cx, cz, rx, rz, ang, th, rnd)
    return g


def slab():
    """A slab about 29 by 20 cm and 3 cm thick, thinner and darker than the shale slab."""
    g = Grid(V)
    nx, nz = 19, 13
    for a in range(nx):
        for k in range(nz):
            chip = (a in (0, nx - 1) or k in (0, nz - 1)) and _h(a // 2, k // 2, 3) % 4 == 0
            if chip:
                continue
            for b in range(2):
                col = SLATE[(_h(a // 4, b, k // 3) >> 3) % 3]
                if b == 1 and k % 4 == 2 and _h(a // 5, k) % 2 == 0:
                    col = SLATE_LINE   # faint cleavage lines on the split face
                if b == 0 and (a in (0, nx - 1) or k in (0, nz - 1)):
                    col = SLATE_EDGE
                g.put(a, b, k, col)
    return g


MODELS = {
    "hematite_ore": lambda: ore("hematite", 98201),
    "limonite_ore": lambda: ore("limonite", 98202),
    "slate_rubble": lambda: rubble(98203),
    "slate_slab": slab,
}


def main():
    boxes = {"_about": "Ground models for the iron ores and slate, from the same cells as their inventory icons (tools/items/iron_slate_art.py). Merged over voxel_items.json by VoxelItems."}
    made = {}
    for key, fn in MODELS.items():
        g = fn()
        d = g.cells()
        made[key] = d
        voxel_icons.render(d, size=64, ss=4, lay=False).save(os.path.join(ICON_DIR, key + ".png"))
        boxes[key] = g.boxes()
        print(key, len(d["c"]), "cells,", len(boxes[key]), "boxes")
    with open(BOX_FILE, "w") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in boxes.items()) + "\n}\n")
    if len(sys.argv) > 1:
        old = json.load(open("assets/models/voxel_items.json"))
        sheet = Image.new("RGBA", (16 + 220 * 4, 520), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, (key, label) in enumerate([("hematite_ore", "Hematite (iron ore)"), ("limonite_ore", "Limonite (iron ore)"),
                                          ("slate_rubble", "Slate rubble"), ("slate_slab", "Slate slab")]):
            sheet.alpha_composite(voxel_icons.render(made[key], size=200, ss=2, lay=False), (16 + 220 * n, 8))
            dr.text((30 + 220 * n, 214), label, fill=(40, 34, 28, 255))
            sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, key + ".png")).convert("RGBA").resize((128, 128), Image.NEAREST), (52 + 220 * n, 240))
        for n, (key, label) in enumerate([("copper_ore", "Copper ore (now)"), ("red_ochre", "Red ochre (now)"),
                                          ("shale_rubble", "Shale rubble (now)"), ("shale_slab", "Shale slab (now)")]):
            sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, key + ".png")).convert("RGBA").resize((128, 128), Image.NEAREST), (52 + 220 * n, 380))
            dr.text((40 + 220 * n, 506), label, fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
