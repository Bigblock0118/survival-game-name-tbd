"""Voxel art for the iron forge's placed pieces (Block, questions 99801 to 99807, 2026-12-27;
docs/roadmap/iron-forge.md):
  stone_anvil  a dressed block of hard stone, a little wider at the foot, its top ground flat and smooth
  iron_anvil   a block anvil of wrought iron set in the top of a sawn wooden stump
  fan_blower   a snail-shaped wooden fan case on a low trestle, a crank on one side, a pulley
               wheel for a mill belt on the other and a square spout at the front for the tuyere
  iron_fan     a smith's hand blower drawn after the old cast and sheet iron ones (asked for by Block,
               2026-12-27: "make metal blower as well", then "use actually forge blowers as reference"):
               a snail-shaped iron case with a round outlet, a gear case and long crank, a three-legged stand

Each model is a grid of small cells, y up, standing on the ground. From them this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn by
    tools/items/voxel_icons.py (the same three-quarter view as the other icons), and
  - the models, `assets/models/voxel_items_forge.json`: boxes in metres in the format of
    voxel_items.json (VoxelItems.VOXEL_FORGE), drawn both lying as an item and set down, and
  - the placed fans in parts, `assets/models/power_models_fans.json`, so their crank and pulley turn.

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
PART_FILE = "assets/models/power_models_fans.json"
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
    """A wooden fan case shaped like a snail shell, about 50 cm across and 20 wide, on a low wooden
    trestle, its spout leaving the case's widest turn toward the front (+z). A crank on the left (-x)
    end of the iron axle, a pulley wheel for a mill belt on the right (+x)."""
    return _fan(False)


def iron_fan():
    """A smith's hand blower after the old cast and sheet iron ones: a snail-shaped iron fan case
    about 45 cm across with its round outlet pipe, a gear case at its side with a long crank and
    wooden knob, the whole on a three-legged iron stand, and a small pulley for a mill belt."""
    return _fan(True)


def _volute(g, cx0, cx1, cy, cz, r0, r1, side_col, rim_col):
    """A fan case across x from cx0 to cx1: a disc whose edge widens from r0 to r1 round one turn,
    starting at the top (toward -z) and ending at the top again, where the outlet leaves forward."""
    for x in range(cx0, cx1 + 1):
        for y in range(cy - r1 - 1, cy + r1 + 2):
            for z in range(cz - r1 - 1, cz + r1 + 2):
                dy, dz = y + 0.5 - cy, z + 0.5 - cz
                d = math.hypot(dy, dz)
                ang = (math.atan2(-dz, dy) + 2 * math.pi) % (2 * math.pi)   # 0 at the top, round toward -z
                r = r0 + (r1 - r0) * ang / (2 * math.pi)
                if d > r:
                    continue
                if x in (cx0, cx1):
                    g.put(x, y, z, rim_col(x, y, z) if d > r - 1.0 else side_col(x, y, z))
                elif d > r - 1.0:
                    g.put(x, y, z, rim_col(x, y, z))


AXLE = 20   # both fans' axle, in cells: half a metre up, in line with a mill's shaft (Block, 2026-12-28)


def _fan(iron):
    g = Grid(V)
    if iron:
        sheet = lambda x, y, z: pick(SHEET, x // 2, y // 3, z // 3)
        rim = lambda x, y, z: RIVET if (y + z) % 4 == 0 and x in (-2, 3) else SEAM
        cy, r0, r1 = AXLE, 6, 12
        _volute(g, -2, 3, cy, 0, r0, r1, sheet, rim)
        for z in range(0, 17):   # the round outlet pipe, off the widest turn at the top, to the front
            for x in range(-1, 3):
                for y in range(cy + r1 - 4, cy + r1 + 1):
                    d = math.hypot(x - 0.5, y - (cy + r1 - 2))
                    if d > 2.6 or (d < 1.5 and z < 16):
                        continue
                    g.put(x, y, z, SEAM if z in (15, 16) else pick(SHEET, z // 3, y))
        for z in (15, 16):   # its flange, to meet the tuyere
            for x in range(-2, 4):
                for y in range(cy + r1 - 5, cy + r1 + 2):
                    if math.hypot(x - 0.5, y - (cy + r1 - 2)) <= 3.4:
                        g.put(x, y, z, SEAM)
        for x in range(-6, -2):   # the gear case at the side, smaller than the fan case, its cap on top
            for y in range(cy - 3, cy + 7):
                for z in range(-3, 3):
                    if math.hypot(max(0, abs(y + 0.5 - cy - 2) - 3), max(0, abs(z + 0.5) - 1)) > 2.6:
                        continue
                    g.put(x, y, z, SEAM if x == -6 and (y + z) % 5 == 0 else pick(IRON, x, y // 2, z // 2))
        for x in (-5, -4):
            for z in (-1, 0):
                g.put(x, cy + 7, z, RIVET)
        for x in range(-9, -6):   # the crank's shaft out of the gear case, high up
            for y in (cy + 4, cy + 5):
                for z in (-1, 0):
                    g.put(x, y, z, pick(IRON, x, y, z))
        for y in range(cy - 6, cy + 6):   # the long crank arm hanging down
            for z in (-1, 0):
                g.put(-9, y, z, pick(IRON, y, z))
        for x in range(-14, -9):   # its wooden knob
            for y in (cy - 7, cy - 6):
                for z in (-1, 0):
                    g.put(x, y, z, pick(WOOD, x, y, z))
        for x in range(4, 7):   # the axle on through to a small pulley for a belt
            for y in (cy - 1, cy):
                for z in (-1, 0):
                    g.put(x, y, z, pick(IRON, x, y, z))
        for y in range(cy - 4, cy + 4):
            for z in range(-4, 4):
                d = math.hypot(y + 0.5 - cy, z + 0.5)
                if d <= 4:
                    for x in (7, 8, 9):
                        g.put(x, y, z, LEATHER if x == 8 and d > 3 else (SEAM if d > 3 else pick(IRON, y, z)))
        # the three-legged stand: a ring under the case, legs splayed to the ground
        hub_y = cy - r0 - 1
        for (fx, fz) in ((0.5, 14.0), (-11.0, -9.0), (12.0, -9.0)):
            for y in range(0, hub_y + 1):
                f = 1.0 - y / hub_y
                lx = int(round(0.5 + (fx - 0.5) * f))
                lz = int(round(0.0 + fz * f))
                foot = 2 if y == 0 else 0   # a broad cast foot on the ground
                for ox in range(-foot, 2 + foot):
                    for oz in range(-foot, 2 + foot):
                        g.put(lx + ox - 1, y, lz + oz - 1, SEAM if y < 2 else pick(IRON, y // 3, lx, lz))
                if 0 < y < hub_y - 1:   # the legs are flat cast bars, wider one way
                    g.put(lx + (1 if fx > 0.5 else -2), y, lz, pick(IRON, y, lx))
        for x in range(-3, 5):
            for z in range(-3, 3):
                g.put(x, hub_y, z, pick(IRON, x, z))
        return g
    side = lambda x, y, z: WOOD_DARK if (y // 2 + z // 2 + x) % 7 == 0 else pick(WOOD, y // 3)
    rim = lambda x, y, z: WOOD_DARK if (y + z) % 4 == 0 else pick(WOOD, y, z)
    cy, r0, r1 = AXLE, 7, 12
    _volute(g, -4, 3, cy, 0, r0, r1, side, rim)
    for z in range(0, 18):   # the square spout off the widest turn, to the front
        for x in range(-2, 2):
            for y in range(cy + r1 - 5, cy + r1 + 1):
                if x in (-2, 1) or y in (cy + r1 - 5, cy + r1):
                    g.put(x, y, z, WOOD_DARK if z in (16, 17) else pick(WOOD, z // 4, y))
    for z in range(-12, 12):   # the trestle: two long rails on four posts
        for x in (-6, -5, 4, 5):
            for y in (8, 9):
                g.put(x, y, z, WOOD_DARK)
    for (x, z) in ((-6, -12), (-6, 10), (4, -12), (4, 10)):
        for y in range(0, 8):
            for ox in (0, 1):
                for oz in (0, 1):
                    g.put(x + ox, y, z + oz, pick(WOOD, x, y, z))
    for x in range(-6, 6):   # cross bars under the case
        for z in (-4, 3):
            g.put(x, 10, z, WOOD_DARK)
    for x in range(-9, 6):
        for y in (cy - 1, cy):
            for z in (-1, 0):
                if x < -4 or x > 3:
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
            for x in (6, 7, 8):
                g.put(x, y, z, LEATHER if x == 7 and d > 4 else (WOOD_DARK if d > 4 else WOOD[1]))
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


def fan_parts(iron):
    """A fan as it stands, in its still part and the two that turn: the crank with its shaft
    and handle, and the pulley wheel. Same cells as the item, so the two always match.
    Returns {part: [cells, height of the axle in cells]}."""
    g = _fan(iron)
    axle = AXLE   # the fan's own axle, which the pulley sits on
    crank_x, crank_axle = (-6, AXLE + 5) if iron else (-4, AXLE)
    parts = {"frame": [{}, 0], "crank": [{}, crank_axle], "pulley": [{}, axle]}
    for (x, y, z), col in g.c.items():
        if x < crank_x and y >= axle - 7 and -1 <= z <= 0:
            k = "crank"
        elif x >= 4 and y >= axle - 5:
            k = "pulley"
        else:
            k = "frame"
        parts[k][0][(x, y, z)] = col
    return g, parts


def write_fan_parts():
    """The placed fans' parts (assets/models/power_models_fans.json, merged into DriveViews' parts)."""
    out = {"_about": "Placed models of the wooden and iron fans in their still and turning parts (the crank, the belt pulley), merged into power_models.json's parts by DriveViews; each turning part about its pivot. Made by tools/items/forge_art.py; regenerate, don't hand-edit."}
    pivots = {}
    for item, iron in (("fan_blower", False), ("iron_fan", True)):
        g, parts = fan_parts(iron)
        xs = [c[0] for c in g.c]
        ox, oz = -(min(xs) + max(xs) + 1) * V / 2, 0.0   # centred across; the axle in the middle of the block, where a shaft comes in
        for k, (cells, axle) in parts.items():
            key = "%s.%s" % (item, k)
            # A turning part's cells are measured from its axle, which runs along x at z 0.
            o = [round(ox, 4), 0.0, round(oz, 4)] if k == "frame" else [round(ox, 4), round(-axle * V, 4), 0.0]
            out[key] = {"v": V, "o": o, "c": sorted(list(p) + list(c) for p, c in cells.items())}
            if k != "frame":
                pivots[key] = [0, round(axle * V, 4), round(oz, 4)]
            print("part", key, len(cells), "cells")
    out["_pivots"] = pivots
    with open(PART_FILE, "w") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in out.items()) + "\n}\n")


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
    write_fan_parts()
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
