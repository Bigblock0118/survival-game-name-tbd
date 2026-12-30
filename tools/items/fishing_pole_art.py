"""Chunky voxel art for the fishing pole (Block, 2026-12-29: line fishing "bank
and canoe", with a pole).

A long peeled pole, bark left on at the grip, shaved down to a thin end, with
the line lashed at the tip and the spare cord wound above the grip. In the
hands it is drawn jointed, so it bends (scripts/player/fishing_pole.gd); this is
the model that lies on the ground and the icon. Drawn in cells in the same frame
as tools/items/harpoon_line_art.py (grip at the origin, the pole up +Y, metres).

Writes the cell model into `assets/models/voxelized.json` as "fishing_pole" and
the icon `assets/textures/items/fishing_pole.png`; with SHEET.png a preview too.

usage (from the repository root):
  python3 -I tools/items/fishing_pole_art.py [SHEET.png]
On a merge conflict in voxelized.json take main's file and run this again, then
`godot --headless --path . --import` and
`godot --headless --path . -s res://tools/ground/write_ground_spots.gd`.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "tools", "items"))
import voxel_icons as vi   # noqa: E402

CELLS = "assets/models/voxelized.json"
ICON = "assets/textures/items/fishing_pole.png"
NAME = "fishing_pole"
V = 0.02   # metres a cell

BARK = (104, 78, 54)
BARK_D = (82, 60, 42)
PEELED = (198, 170, 120)
PEELED_D = (166, 138, 94)
PEELED_L = (214, 190, 144)
KNOT = (124, 92, 58)
ROPE = (150, 134, 98)
ROPE_D = (112, 98, 70)


def model():
    c = {}
    for y in range(-21, 100):
        thick = y < 52   # two cells across, then shaved down to one
        for x in ((0, 1) if thick else (0,)):
            for z in ((0, 1) if thick else (0,)):
                if y < 6:
                    col = BARK_D if (y * 3 + x + z * 2) % 7 == 0 else BARK
                elif y in (22, 23, 41) and x == 1:
                    col = KNOT
                elif (y * 7 + x * 3 + z) % 11 == 0:
                    col = PEELED_D
                elif (y + x) % 9 == 4:
                    col = PEELED_L
                else:
                    col = PEELED
                c[(x, y, z)] = col
    r = 1.9   # spare cord wound above the grip
    for turn in range(3):
        for k in range(20):
            a = k / 20.0 * math.tau
            x, z = int(round(0.5 + math.cos(a) * r)), int(round(0.5 + math.sin(a) * r))
            for dy in (0, 1):
                c.setdefault((x, 9 + turn * 2 + dy, z), ROPE if (k + turn) % 4 else ROPE_D)
    for y in range(95, 99):   # the lashing at the tip
        for x, z in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            c[(x, y, z)] = ROPE if y % 2 else ROPE_D
    xs, ys, zs = zip(*c)
    mx, my, mz = min(xs), min(ys), min(zs)
    cells = [[x - mx, y - my, z - mz] + list(col) for (x, y, z), col in sorted(c.items())]
    o = [round((mx - 1.0) * V, 4), round(my * V, 4), round((mz - 1.0) * V, 4)]
    return {"v": V, "o": o, "lie": round(2 * V, 4), "src": "tools/items/fishing_pole_art.py", "c": cells}


def main():
    d = model()
    allc = json.load(open(CELLS))
    allc[NAME] = d
    with open(CELLS, "w") as f:
        json.dump(allc, f, separators=(",", ":"))
    vi.render(d).save(ICON)
    print("cells", len(d["c"]), "->", CELLS, "; icon ->", ICON)
    if len(sys.argv) > 1:
        vi.render(d, size=480, ss=2).save(sys.argv[1])


if __name__ == "__main__":
    main()
