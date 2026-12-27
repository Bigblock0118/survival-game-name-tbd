"""Voxel art for the iron forge's placed pieces (Block, questions 99801 to 99807, 2026-12-27;
docs/roadmap/iron-forge.md):
  stone_anvil  a dressed block of hard stone, a little wider at the foot, its top ground flat and smooth
  iron_anvil   a block anvil of wrought iron set in the top of a sawn wooden stump
  fan_blower   a wooden fan case on a low frame: a round drum with a crank on one side, a pulley
               wheel for a mill belt on the other and a square spout at the front for the tuyere
  iron_fan     the same fan with a case of riveted iron sheet on an iron-shod frame, its spout
               longer, an iron pulley and crank (asked for by Block, 2026-12-27: "make metal blower as well")

Each model is a grid of small cells, y up, standing on the ground. From them this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn by
    tools/items/voxel_icons.py (the same three-quarter view as the other icons), and
  - the models, `assets/models/voxel_items_forge.json`: boxes in metres in the format of
    voxel_items.json (VoxelItems.VOXEL_FORGE), drawn both lying as an item and set down.

Run from the repository root: python3 -I tools/items/forge_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from moor_art import Grid   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_forge.json"
V = 0.025

STONE = [(198, 194, 184), (188, 184, 174), (206, 200, 188), (180, 176, 166)]
STONE_TOP = [(222, 218, 210), (214, 210, 202)]
CHISEL = (166, 162, 152)
IRON = [(104, 102, 104), (94, 92, 94), (112, 110, 112)]
IRON_FACE = [(176, 176, 180), (166, 166, 170)]
SCALE = (70, 66, 66)
BARK = [(112, 84, 58), (100, 74, 50), (122, 92, 64)]
END = [(214, 180, 128), (202, 168, 118)]
RING = (180, 146, 98)
WOOD = [(196, 156, 106), (184, 144, 96), (204, 166, 116)]
WOOD_DARK = (150, 114, 74)
LEATHER = (124, 82, 52)


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def pick(cols, *k):
    return cols[_h(*k) % len(cols)]


def stone_anvil():
    """About 36 cm across, 30 deep and 45 tall: a wider foot course, chisel marks down the sides."""
    g = Grid(V)
    for y in range(18):
        w = 8 if y < 3 else 7
        d = 7 if y < 3 else 6
        for x in range(-w, w):
            for z in range(-d, d):
                edge = x in (-w, w - 1) or z in (-d, d - 1)
                if y == 17:
                    g.put(x, y, z, pick(STONE_TOP, x // 3, z // 3))
                elif edge and _h(x, y, z) % 7 == 0:
                    g.put(x, y, z, CHISEL)
                else:
                    g.put(x, y, z, pick(STONE, x // 3, y // 2, z // 3))
    return g


def iron_anvil():
    """A sawn stump 40 cm across and 45 tall with a block anvil of iron set in its top: the anvil
    30 cm long, 18 wide, 20 tall, waisted a little, its face ground bright."""
    g = Grid(V)
    r = 8
    for y in range(18):
        for x in range(-r, r):
            for z in range(-r, r):
                d = math.hypot(x + 0.5, z + 0.5)
                if d > r:
                    continue
                if y == 17:
                    g.put(x, y, z, RING if abs(d - 5) < 0.5 or abs(d - 2.5) < 0.5 else END[0])
                elif d > r - 1.2:
                    g.put(x, y, z, pick(BARK, x, y // 4, z))
                else:
                    g.put(x, y, z, pick(WOOD, x, y, z))
    for y in range(8):
        lx = 6 if y in (0, 1, 6, 7) else 5
        lz = 4 if y in (0, 1, 6, 7) else 3
        for x in range(-lx, lx):
            for z in range(-lz, lz):
                yy = 18 + y
                if y == 7:
                    g.put(x, yy, z, pick(IRON_FACE, x, z))
                elif _h(x, yy, z) % 9 == 0:
                    g.put(x, yy, z, SCALE)
                else:
                    g.put(x, yy, z, pick(IRON, x // 3, y // 2, z // 3))
    return g


SHEET = [(156, 156, 160), (146, 146, 150), (164, 162, 166)]
SEAM = (112, 110, 114)
RIVET = (86, 84, 86)


def fan_blower():
    """A round wooden case 50 cm across and 30 wide on two low skids, its spout to the front (+z).
    A crank on the left (-x) end of the iron axle, a pulley wheel for a belt on the right (+x)."""
    return _fan(False)


def iron_fan():
    """The fan with its case of iron sheet riveted along the seams, on skids shod with iron."""
    return _fan(True)


def _fan(iron):
    g = Grid(V)
    R = 10
    cy = 13
    for x in range(-6, 6):   # the drum, across x
        for y in range(cy - R, cy + R):
            for z in range(-R, R):
                d = math.hypot(y + 0.5 - cy, z + 0.5)
                if d > R:
                    continue
                side = x in (-6, 5)
                rim = abs(d - (R - 0.6)) < 0.6
                if iron and side:
                    g.put(x, y, z, (RIVET if _h(y, z) % 3 == 0 else SEAM) if rim else pick(SHEET, y // 4, z // 4))
                elif iron and d > R - 1.2:
                    g.put(x, y, z, RIVET if x in (-5, 4) and (y + z) % 3 == 0 else (SEAM if x == 0 else pick(SHEET, x // 3, y, z)))
                elif side:
                    g.put(x, y, z, WOOD_DARK if rim else pick(WOOD, y // 3))
                elif d > R - 1.2:
                    g.put(x, y, z, WOOD_DARK if (y + z) % 4 == 0 else pick(WOOD, y, z))
    for z in range(0, 20 if iron else 16):   # the square spout, low at the front
        for x in range(-3, 3):
            for y in range(cy - R, cy - R + 6):
                edge = x in (-3, 2) or y in (cy - R, cy - R + 5)
                if edge:
                    if iron:
                        g.put(x, y, z + R - 2, RIVET if z % 5 == 2 and x in (-3, 2) else pick(SHEET, z // 4, y))
                    else:
                        g.put(x, y, z + R - 2, pick(WOOD, z // 4))
    for z in range(-R + 1, R + 2):   # the skids
        for x in (-6, -5, 4, 5):
            for y in (0, 1, 2):
                g.put(x, y, z, (SEAM if y == 0 else WOOD_DARK) if iron else WOOD_DARK)
    for x in range(-9, 9):   # the iron axle through the case
        for y in (cy - 1, cy):
            for z in (-1, 0):
                if x < -6 or x > 5:
                    g.put(x, y, z, pick(IRON, x, y, z))
    for y in range(cy, cy + 6):   # the crank arm, then its wooden handle
        for z in (-1, 0):
            g.put(-9, y, z, pick(IRON, y, z))
    for x in range(-13, -9):
        for y in (cy + 5, cy + 6):
            for z in (-1, 0):
                g.put(x, y, z, pick(WOOD, x, y, z))
    for y in range(cy - 5, cy + 5):   # the pulley wheel, grooved, on the right
        for z in range(-5, 5):
            d = math.hypot(y + 0.5 - cy, z + 0.5)
            if d > 5:
                continue
            for x in (7, 8, 9):
                if x == 8 and d > 4:
                    g.put(x, y, z, LEATHER)
                elif iron:
                    g.put(x, y, z, SEAM if d > 4 else pick(IRON, y, z))
                else:
                    g.put(x, y, z, WOOD_DARK if d > 4 else WOOD[1])
    return g


def hollow(g):
    """Drops cells shut in on all six sides: nobody sees them, and they cost boxes."""
    keep = {}
    for (x, y, z), col in g.c.items():
        n = [(x + 1, y, z), (x - 1, y, z), (x, y + 1, z), (x, y - 1, z), (x, y, z + 1), (x, y, z - 1)]
        if y == 0 or not all(k in g.c for k in n):
            keep[(x, y, z)] = col
    g.c = keep
    return g


MODELS = {"stone_anvil": stone_anvil, "iron_anvil": iron_anvil, "fan_blower": fan_blower, "iron_fan": iron_fan}


def main():
    boxes = {"_about": "Models for the iron forge's placed pieces, from the same cells as their inventory icons (tools/items/forge_art.py). Merged over voxel_items.json by VoxelItems."}
    made = {}
    for key, fn in MODELS.items():
        g = hollow(fn())
        d = g.cells()
        made[key] = d
        voxel_icons.render(d, size=64, ss=4, lay=False).save(os.path.join(ICON_DIR, key + ".png"))
        boxes[key] = g.boxes()
        print(key, len(d["c"]), "cells,", len(boxes[key]), "boxes")
    with open(BOX_FILE, "w") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in boxes.items()) + "\n}\n")
    if len(sys.argv) > 1:
        labels = [("stone_anvil", "Stone anvil"), ("iron_anvil", "Iron anvil on its stump"), ("fan_blower", "Wooden fan"), ("iron_fan", "Iron fan")]
        sheet = Image.new("RGBA", (16 + 260 * len(labels), 420), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, (key, label) in enumerate(labels):
            sheet.alpha_composite(voxel_icons.render(made[key], size=240, ss=2, lay=False), (16 + 260 * n, 8))
            dr.text((30 + 260 * n, 254), label, fill=(40, 34, 28, 255))
            sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, key + ".png")).convert("RGBA").resize((128, 128), Image.NEAREST), (72 + 260 * n, 276))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
