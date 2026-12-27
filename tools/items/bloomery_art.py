"""Voxel art for the bloomery's items (Block, 2026-12-27; docs/roadmap/bloomery.md):
  straw_clay        a stiff lump of brown clay kneaded with short pale straw ends sticking out
  roasted_hematite  hematite lumps roasted in a fire: darker, deeper red, cracked, a little soot
  roasted_limonite  limonite lumps roasted in a fire: turned from rusty brown to red-brown, cracked
  iron_bloom        a spongy, pitted lump of dark iron with glassy black slag and rusty spots

Each model is a grid of small cells, y up, lying on the ground, the size of its neighbour (the
ore lumps of tools/items/iron_slate_art.py, a clay lump). From them this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn by
    tools/items/voxel_icons.py (the same three-quarter view as the other icons), and
  - the ground models, `assets/models/voxel_items_bloomery.json`: boxes in metres in the
    format of voxel_items.json (VoxelItems.VOXEL_BLOOMERY), so an item lying in the world
    is the model of its icon.

Run from the repository root: python3 -I tools/items/bloomery_art.py [SHEET.png]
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
BOX_FILE = "assets/models/voxel_items_bloomery.json"
V = 0.015

CLAY = [(150, 140, 126), (138, 128, 114), (160, 150, 136)]   # the grey clay, warmed by the straw
STRAW = [(214, 190, 120), (198, 172, 104)]
RH = [(104, 44, 36), (92, 38, 32), (116, 50, 40)]       # roasted hematite
RH_CRACK = (50, 26, 22)
RH_SOOT = (62, 56, 54)
RL = [(128, 58, 38), (116, 52, 34), (138, 66, 42)]      # roasted limonite
RL_CRACK = (66, 34, 24)
IRON = [(70, 68, 70), (62, 60, 62), (80, 78, 80)]
SLAG = [(28, 26, 28), (40, 36, 34)]
RUST = (122, 66, 40)


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def blob(g, cx, cz, rx, ry, rz, seed, colour):
    """A rough lump centred on (cx, cz) cells, base on the ground; colour(gx, b, gz, h, x, y, z) gives
    each cell's colour, or None to leave a hole."""
    n = int(math.ceil(max(rx, ry, rz))) + 1
    for a in range(-n, n + 1):
        for b in range(0, 2 * n + 1):
            for k in range(-n, n + 1):
                x, y, z = a + 0.5, b + 0.5 - ry, k + 0.5
                wob = 1.0 + 0.2 * (((_h(a // 2, b // 2, k // 2, seed) % 100) / 100.0) - 0.5)
                if (x / rx) ** 2 + (y / ry) ** 2 + (z / rz) ** 2 > wob:
                    continue
                gx, gz = cx + a, cz + k
                col = colour(gx, b, gz, _h(gx, b, gz, seed), x, y, z)
                if col is not None:
                    g.put(gx, b, gz, col)


def roasted(look, seed):
    """Three roasted lumps, like the raw ore's, darker and cracked."""
    rnd = random.Random(seed)
    g = Grid(V)
    base, crack = (RH, RH_CRACK) if look == "hematite" else (RL, RL_CRACK)

    def col(gx, b, gz, h, x, y, z):
        c = base[(_h(gx // 2, b // 2, gz // 2, seed) >> 4) % 3]
        if (gx + 2 * b) % 7 == 0 or (gz - b) % 9 == 0:   # cracks from the heat
            c = crack
        if look == "hematite" and b >= 4 and h % 5 == 0:
            c = RH_SOOT
        return c
    for cx, cz, r in [(-3, -2, 3.4), (3, -1, 2.9), (0, 4, 2.6)]:
        blob(g, cx, cz, r * rnd.uniform(0.95, 1.15), r * 0.7, r * rnd.uniform(0.85, 1.0), seed + cx, col)
    return g


def straw_clay():
    """One lump about 13 cm across, kneaded, with straw ends poking out."""
    g = Grid(V)

    def col(gx, b, gz, h, x, y, z):
        c = CLAY[(_h(gx // 2, b // 2, gz // 2, 3) >> 4) % 3]
        if h % 6 == 0:
            c = STRAW[h % 2]
        return c
    blob(g, 0, 0, 4.6, 2.9, 4.0, 98701, col)
    # straw ends sticking out of the clay
    for sx, sz, dx, dz, ln in [(4, 1, 1, 0, 3), (-4, -2, -1, 0, 2), (1, 4, 0, 1, 3), (-2, -4, 0, -1, 2), (3, -3, 1, -1, 2)]:
        for i in range(ln):
            g.put(sx + dx * i, 2, sz + dz * i, STRAW[i % 2])
    return g


def bloom():
    """A spongy lump of iron about 14 cm across, pitted, with slag in the pits and rust spots."""
    g = Grid(V)

    def col(gx, b, gz, h, x, y, z):
        if h % 9 == 0 and b > 0:
            return None   # the sponge's holes
        c = IRON[(_h(gx // 2, b // 2, gz // 2, 5) >> 4) % 3]
        if h % 7 == 0:
            c = SLAG[h % 2]
        elif h % 17 == 0:
            c = RUST
        return c
    blob(g, 0, 0, 4.8, 3.4, 4.4, 98704, col)
    return g


MODELS = {
    "straw_clay": straw_clay,
    "roasted_hematite": lambda: roasted("hematite", 98703),
    "roasted_limonite": lambda: roasted("limonite", 98713),
    "iron_bloom": bloom,
}


def main():
    boxes = {"_about": "Ground models for the bloomery's items, from the same cells as their inventory icons (tools/items/bloomery_art.py). Merged over voxel_items.json by VoxelItems."}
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
        labels = [("straw_clay", "Straw-tempered clay"), ("roasted_hematite", "Roasted hematite"),
                  ("roasted_limonite", "Roasted limonite"), ("iron_bloom", "Iron bloom")]
        sheet = Image.new("RGBA", (16 + 220 * 4, 520), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, (key, label) in enumerate(labels):
            sheet.alpha_composite(voxel_icons.render(made[key], size=200, ss=2, lay=False), (16 + 220 * n, 8))
            dr.text((30 + 220 * n, 214), label, fill=(40, 34, 28, 255))
            sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, key + ".png")).convert("RGBA").resize((128, 128), Image.NEAREST), (52 + 220 * n, 240))
        for n, (key, label) in enumerate([("clay", "Clay (now)"), ("hematite_ore", "Hematite (raw)"),
                                          ("limonite_ore", "Limonite (raw)"), ("copper_cake", "Copper ingot (now)")]):
            p = os.path.join(ICON_DIR, key + ".png")
            if os.path.exists(p):
                sheet.alpha_composite(Image.open(p).convert("RGBA").resize((128, 128), Image.NEAREST), (52 + 220 * n, 380))
            dr.text((40 + 220 * n, 506), label, fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
