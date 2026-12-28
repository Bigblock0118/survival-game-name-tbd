"""Voxel art for bog iron (Block, 2026-12-27; docs/roadmap/iron-ore-and-slate.md):
  bog_iron_ore  a small heap of knobbly, porous nodules dug from under the fen's peat: dark rust
                brown with orange-rust knobs and black-brown pits, rounder and darker than
                limonite's lumps from the rock
  roasted_bog_iron  the same nodules roasted in a fire for the bloomery: red-brown, cracked
                (like the bloomery's roasted hematite and limonite, tools/items/bloomery_art.py)

The model is a grid of small cells, y up, lying on the ground, the size of the other ores. From
it this script writes the 64x64 inventory icons, `assets/textures/items/<id>.png` (drawn by
tools/items/voxel_icons.py), and the ground models in `assets/models/voxel_items_bog_iron.json`
(VoxelItems.VOXEL_BOG_IRON), so the item lying in the world is the model of its icon.

Run from the repository root: python3 -I tools/items/bog_iron_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for a new icon.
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
BOX_FILE = "assets/models/voxel_items_bog_iron.json"
V = 0.015

BOG = [(104, 54, 30), (92, 48, 28), (116, 60, 32)]
KNOB = [(146, 78, 38), (134, 70, 34)]
PIT = (58, 34, 22)
ROAST = [(104, 46, 30), (92, 40, 27), (116, 52, 33)]
ROAST_KNOB = [(132, 60, 38), (122, 54, 35)]
ROAST_CRACK = (54, 28, 20)


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def nodule(g, cx, cz, r, rnd, roast=False):
    """A round, knobbly nodule centred on (cx, cz) cells, base on the ground."""
    n = int(math.ceil(r)) + 1
    for a in range(-n, n + 1):
        for b in range(0, 2 * n + 1):
            for k in range(-n, n + 1):
                x, y, z = a + 0.5, b + 0.5 - r * 0.85, k + 0.5
                knob = 0.25 * (((_h(a // 2, b // 2, k // 2, cx, cz) % 100) / 100.0) - 0.3)
                if (x * x + (y / 0.85) ** 2 + z * z) / (r * r) > 1.0 + knob:
                    continue
                gx, gz = cx + a, cz + k
                h = _h(gx, b, gz, 11)
                body, knobs, pit = (ROAST, ROAST_KNOB, ROAST_CRACK) if roast else (BOG, KNOB, PIT)
                col = body[(_h(gx // 2, b // 2, gz // 2) >> 4) % 3]
                if knob > 0.08 and h % 3 == 0:
                    col = knobs[h % 2]   # rusty knobs stand out
                if h % 7 == 0 or (roast and ((gx + 2 * b) % 7 == 0 or (gz - b) % 9 == 0)):
                    col = pit   # pits, and cracks from the heat once roasted
                g.put(gx, b, gz, col)


def heap(seed, roast=False):
    """Five nodules lying together, about the size of the other ore heaps."""
    rnd = random.Random(seed)
    g = Grid(V)
    for cx, cz, r in [(-3, -2, 3.0), (3, -2, 2.6), (0, 3, 2.8), (-5, 3, 2.0), (5, 3, 1.8)]:
        nodule(g, cx, cz, r * rnd.uniform(0.92, 1.1), rnd, roast)
    return g


MODELS = {"bog_iron_ore": lambda: heap(31050), "roasted_bog_iron": lambda: heap(31050, True)}


def main():
    boxes = {"_about": "Ground models for bog iron and roasted bog iron, from the same cells as their inventory icons (tools/items/bog_iron_art.py). Merged over voxel_items.json by VoxelItems."}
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
        sheet = Image.new("RGBA", (16 + 220 * 3, 380), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        sheet.alpha_composite(voxel_icons.render(made["bog_iron_ore"], size=200, ss=2, lay=False), (16, 8))
        dr.text((30, 214), "Bog iron (new)", fill=(40, 34, 28, 255))
        sheet.alpha_composite(voxel_icons.render(made["roasted_bog_iron"], size=200, ss=2, lay=False), (236, 8))
        dr.text((250, 214), "Roasted bog iron (new)", fill=(40, 34, 28, 255))
        for n, key in enumerate(["bog_iron_ore", "roasted_bog_iron", "roasted_limonite"]):
            sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, key + ".png")).convert("RGBA").resize((128, 128), Image.NEAREST), (52 + 220 * n, 236))
        dr.text((482, 214), "Roasted limonite (now)", fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
