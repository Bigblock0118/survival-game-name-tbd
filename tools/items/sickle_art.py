"""Chunky voxel art for the flint sickle (Block chose it, 2026-12-22): three
sharp flakes set in a row in a groove along a straight wooden haft and glued
there with pitch, the way the earliest sickles were made.

The model is drawn in cells like the hand-built tools of the art generator's
tools_voxel.py, in the same frame as the stone knife (grip at the origin, the
haft up +Y, metres), so the held pose and grip fit without a turn. The flakes
stick out on the -X side, the edge the swing leads with. The flakes are drawn
in the tool models' chert, so a sickle made with flint or obsidian flakes is
drawn in its own stone (StoneLooks).

This script writes
  - the cell model, merged into `assets/models/voxelized.json` as "sickle"
    (with "lie", so it lies flat on the ground, and a "src" under tools/, so
    HeldModels.pack_model draws it in the hand), and
  - the 64x64 inventory icon, `assets/textures/items/sickle.png`, the model
    laid flat and drawn with the art generator's isometric box renderer
    (`pottery_icons_voxel.py`, also used for the antler and mining icons).

usage (from the repository root):
  python3 -I tools/items/sickle_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds tools_voxel.py and pottery_icons_voxel.py (textures/generator
in the project files). On a merge conflict in voxelized.json take main's file
and run this again. Run `godot --headless --path . --import` after a new icon.
"""
import json
import os
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/sickle_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
import tools_voxel as tv   # noqa: E402
from tools_voxel import Grid, WOOD, WOOD_D, WOOD_L, RESIN, CHERT, CHERT_D, CHERT_L, scars   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

CELLS = "assets/models/voxelized.json"
ICON = "assets/textures/items/sickle.png"
NAME = "sickle"
TAR = (46, 34, 28)   # birch tar or pitch, set hard and dark along the groove


def sickle():
    g = Grid(0.01)
    # the haft: a straight stick 42 cm long, a little wider at the butt
    g.rod(0.0, 0.0, -0.12, 0.27, 0.026, WOOD, WOOD_D, 5)
    g.box(-0.016, -0.135, -0.016, 0.016, -0.12, 0.016, WOOD_D)
    # the front end, rounded off
    g.box(-0.008, 0.27, -0.008, 0.008, 0.29, 0.008, WOOD)
    g.box(-0.004, 0.29, -0.004, 0.004, 0.30, 0.004, WOOD_L)
    # the groove along the -X side, filled with tar that oozes past the flakes
    g.box(-0.02, 0.085, -0.005, -0.013, 0.275, 0.005, TAR)
    # three flakes in a row, each a little proud of the last, the edge toothed
    for n, (y0, y1) in enumerate([(0.09, 0.145), (0.150, 0.205), (0.210, 0.265)]):
        out = 0.042 + n * 0.003
        g.box(-0.03, y0, -0.005, -0.02, y1, 0.005, CHERT)
        g.box(-out, y0 + 0.005, -0.005, -0.03, y1 - 0.005, 0.005, CHERT_L)
        # teeth: every other cell of the edge row left out
        a = g.i(-out)
        for b in range(g.i(y0 + 0.005), g.i(y1 - 0.005)):
            if b % 2 == 0:
                for k in (g.i(-0.005), g.i(0.0)):
                    g.c.pop((a, b, k), None)
        # tar at each joint between flakes
        g.box(-0.024, y1, -0.004, -0.02, y1 + 0.005, 0.004, TAR)
    scars(g, [CHERT, CHERT, CHERT_L, CHERT_D, CHERT], seed=11)
    return g


def laid_boxes(g):
    """The cells as boxes in centimetres, the model laid flat for the icon:
    its length (Y) along x, its thickness (Z) up and its width (X) along z."""
    out = []
    v = g.v * 100.0
    for (a, b, k), col in g.c.items():
        x, y, z = b * v, k * v, -a * v
        out.append(([x, y, z, x + v, y + v, z + v], col))
    return out


def main():
    g = sickle()
    with open(CELLS) as f:
        data = json.load(f)
    data[NAME] = tv.entry(NAME, g)
    data[NAME]["src"] = "tools/items/sickle_art.py"
    res = {"_about": data.pop("_about", "")}
    for k in sorted(data):
        res[k] = data[k]
    with open(CELLS, "w") as f:
        json.dump(res, f, separators=(",", ":"))
    print("wrote", NAME, len(g.c), "cells to", CELLS)
    icon = pv.render(laid_boxes(g))
    icon.save(ICON)
    print("wrote", ICON)
    if SHEET:
        cell = 256
        sheet = Image.new("RGBA", (cell, cell + 24), (44, 38, 34, 255))
        sheet.alpha_composite(icon.resize((cell - 32, cell - 32), Image.NEAREST), (16, 8))
        ImageDraw.Draw(sheet).text((12, cell - 4), NAME, fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
