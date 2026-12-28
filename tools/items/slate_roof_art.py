"""Voxel art for the roofing slate (Block, 2026-12-28; docs/roadmap/slate-roofs.md):
  roofing_slate  a small pile of thin, squared slates, each a little off the one below,
                 dark blue-grey, edges lighter where they were trimmed

A grid of small cells, y up, lying on the ground. From it this script writes
  - the 64x64 inventory icon, `assets/textures/items/roofing_slate.png`, drawn by
    tools/items/voxel_icons.py (the same three-quarter view as the other icons), and
  - the ground model, `assets/models/voxel_items_slate_roof.json`: boxes in metres in the
    format of voxel_items.json (VoxelItems.VOXEL_SLATE_ROOF), so an item lying in the world
    is the model of its icon.

Run from the repository root: python3 -I tools/items/slate_roof_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for the new icon.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from moor_art import Grid   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_slate_roof.json"
V = 0.015

SLATE = [(80, 86, 98), (72, 78, 90), (88, 94, 106)]
SLATE_EDGE = (110, 116, 128)
SLATE_LINE = (62, 68, 80)


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def pile():
    """Five squared slates, 13 by 8 cells (about 20 by 12 cm), stacked a little askew."""
    g = Grid(V)
    nx, nz = 13, 8
    for layer, (ox, oz) in enumerate([(0, 0), (1, 1), (-1, 0), (1, -1), (0, 1)]):
        for a in range(nx):
            for k in range(nz):
                edge = a in (0, nx - 1) or k in (0, nz - 1)
                if edge and (a in (0, nx - 1)) and (k in (0, nz - 1)):
                    continue   # square corners trimmed off a hair
                col = SLATE[(_h(a // 3, layer, k // 3) >> 3) % 3]
                if layer == 4 and not edge and (a + 2 * k) % 6 == 0:
                    col = SLATE_LINE   # faint cleavage lines on the top slate
                if edge:
                    col = SLATE_EDGE
                g.put(a + ox, layer, k + oz, col)
    return g


def main():
    boxes = {"_about": "Ground model for the roofing slate, from the same cells as its inventory icon (tools/items/slate_roof_art.py). Merged over voxel_items.json by VoxelItems."}
    g = pile()
    d = g.cells()
    voxel_icons.render(d, size=64, ss=4, lay=False).save(os.path.join(ICON_DIR, "roofing_slate.png"))
    boxes["roofing_slate"] = g.boxes()
    print("roofing_slate", len(d["c"]), "cells,", len(boxes["roofing_slate"]), "boxes")
    with open(BOX_FILE, "w") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in boxes.items()) + "\n}\n")
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (16 + 220 * 2, 260), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        sheet.alpha_composite(voxel_icons.render(d, size=200, ss=2, lay=False), (16, 8))
        dr.text((30, 214), "Roofing slate", fill=(40, 34, 28, 255))
        sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, "slate_slab.png")).convert("RGBA").resize((128, 128), Image.NEAREST), (16 + 220 + 36, 40))
        dr.text((16 + 220 + 30, 214), "Slate slab (now)", fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
