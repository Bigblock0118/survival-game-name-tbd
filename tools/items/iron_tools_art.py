"""Voxel art for the pieces of the full iron tool set that have no copper counterpart (asked for by
Block, 2026-12-28; docs/roadmap/iron-forge.md):
  iron_spade_shoe  a band of iron bent round the end of a spade's blade, open at the top
  iron_shod_spade  the wooden spade's own cells with that shoe on its edge
  iron_bracket     a strap turned to a square bend with a slanting brace
  iron_straps      three long punched straps laid one across another

The iron saw, chisel, adze, hoe and sickle have no art of their own: the game recolours the copper
and bronze models and icons along wrought iron's ramp (StoneLooks).

Writes the icons in assets/textures/items/, the box models in assets/models/voxel_items_iron_tools.json
(VoxelItems.VOXEL_IRON_TOOLS) and the spade's cell model in assets/models/voxel_items_iron_spade.json
(VoxelItems.VOXEL_IRON_SPADE).

Run from the repository root: python3 -I tools/items/iron_tools_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from moor_art import Grid   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_iron_tools.json"
SPADE_FILE = "assets/models/voxel_items_iron_spade.json"
V = 0.02

IRON = [(104, 102, 106), (96, 94, 98), (112, 110, 116)]
EDGE = [(182, 184, 190), (168, 170, 176)]
HOLE = (46, 44, 46)


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def pick(cols, *k):
    return cols[_h(*k) % len(cols)]


def iron_spade_shoe():
    """About 26 cm wide and 20 deep, lying flat: a broad curved edge and two arms up the blade's sides."""
    g = Grid(V)
    rows = {0: (-3, 3), 1: (-5, 5), 2: (-6, 6), 3: (-6, 6)}   # z from the edge -> x from, to
    for z in range(10):
        x0, x1 = rows.get(z, (-6, 6))
        for x in range(x0, x1 + 1):
            arm = x <= x0 + 1 or x >= x1 - 1
            if z > 3 and not arm:
                continue
            for y in range(2):
                col = pick(EDGE, x, z) if z <= 1 or (z == 2 and abs(x) > 3) else pick(IRON, x // 2, z // 2, y)
                g.put(x, y, 9 - z, col)
    for x in (-5, 5):
        for z in (6, 2):
            g.put(x, 1, z, HOLE)
    g.put(0, 1, 7, HOLE)
    return g


def iron_bracket():
    """A square bend about 24 cm on each arm with a brace across it, standing on its foot."""
    g = Grid(V)
    for z in range(-2, 2):
        for x in range(12):
            for y in (0, 1):
                g.put(x, y, z, pick(IRON, x // 2, y, z))
        for y in range(12):
            for x in (0, 1):
                g.put(x, y, z, pick(IRON, x, y // 2, z))
    for i in range(2, 9):
        for z in (-1, 0):
            g.put(i, 10 - i, z, pick(IRON, i, z))
            g.put(i, 11 - i, z, pick(EDGE, i, z))
    for at in ((9, 1, -1), (5, 1, 0), (1, 9, -1), (1, 5, 0)):
        g.put(*at, HOLE)
    return g


def iron_straps():
    """Three straps about 44 cm long and 6 wide, rounded at the ends, laid slantwise on one another."""
    g = Grid(V)
    for n, (z0, slant) in enumerate(((-6, 3), (0, -2), (5, 0))):
        for x in range(-11, 12):
            z = z0 + round(slant * x / 22.0)
            ends = abs(x) == 11
            for dz in (range(1, 2) if ends else range(3)):
                g.put(x, n, z + dz, pick(EDGE, x, n) if dz == 0 else pick(IRON, x // 3, n, dz))
            if x % 6 == 0 and not ends:
                g.put(x, n, z + 1, HOLE)
    return g


def iron_shod_spade():
    """The wooden spade's cells, the last five rows and the lower sides of its blade sheathed in iron."""
    d = json.load(open("assets/models/voxelized.json"))["wooden_spade"]
    cells = {(c[0], c[1], c[2]): tuple(c[3:6]) for c in d["c"]}
    tip = max(k[1] for k in cells)
    rows = {}
    for x, y, z in cells:
        lo, hi = rows.get(y, (x, x))
        rows[y] = (min(lo, x), max(hi, x))
    for (x, y, z) in list(cells):
        lo, hi = rows[y]
        low = y > tip - 4
        side = y > tip - 10 and (x <= lo + 1 or x >= hi - 1)
        if low or side:
            cells[(x, y, z)] = pick(EDGE, x, z) if y >= tip - 1 else pick(IRON, x // 2, y // 2, z)
    lo, hi = rows[tip]
    for x in range(lo + 1, hi):   # the shoe's edge, a row past the wood
        for z in (0, 1):
            cells[(x, tip + 1, z)] = pick(EDGE, x, z)
    out = dict(d)
    out["c"] = sorted([x, y, z] + list(col) for (x, y, z), col in cells.items())
    out["src"] = "tools/items/iron_tools_art.py:iron_shod_spade"
    return out


BOXED = {"iron_spade_shoe": iron_spade_shoe, "iron_bracket": iron_bracket, "iron_straps": iron_straps}
LABELS = [("iron_spade_shoe", "Iron spade shoe"), ("iron_shod_spade", "Iron-shod spade"), ("iron_bracket", "Iron bracket"), ("iron_straps", "Iron strap fittings")]


def main():
    boxes = {"_about": "Models of the iron spade shoe, bracket and strap fittings, from the same cells as their icons (tools/items/iron_tools_art.py). Merged over voxel_items.json by VoxelItems."}
    made = {}
    for key, fn in BOXED.items():
        g = fn()
        made[key] = g.cells()
        voxel_icons.render(made[key], size=64, ss=4, lay=False).save(os.path.join(ICON_DIR, key + ".png"))
        boxes[key] = g.boxes()
        print(key, len(made[key]["c"]), "cells,", len(boxes[key]), "boxes")
    spade = iron_shod_spade()
    made["iron_shod_spade"] = spade
    voxel_icons.render(spade).save(os.path.join(ICON_DIR, "iron_shod_spade.png"))
    print("iron_shod_spade", len(spade["c"]), "cells")
    with open(BOX_FILE, "w") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in boxes.items()) + "\n}\n")
    with open(SPADE_FILE, "w") as f:
        f.write('{"iron_shod_spade": %s}\n' % json.dumps(spade, separators=(",", ":")))
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (16 + 260 * len(LABELS), 420), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, (key, label) in enumerate(LABELS):
            sheet.alpha_composite(voxel_icons.render(made[key], size=240, ss=2, lay=key == "iron_shod_spade"), (16 + 260 * n, 8))
            dr.text((30 + 260 * n, 254), label, fill=(40, 34, 28, 255))
            sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, key + ".png")).convert("RGBA").resize((128, 128), Image.NEAREST), (72 + 260 * n, 276))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
