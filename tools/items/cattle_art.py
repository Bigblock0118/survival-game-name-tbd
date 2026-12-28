"""Art for cattle (Block, 2026-12-28; docs/design/cattle.md):

- the cattle coat, assets/textures/entities/surface_coat_cattle.png: the wolf's
  coat with its shading kept, moved to a pale cream so CattleModels can tint it
  red, black, dun or brown;
- cells for the rope halter, the carved yoke, the pack saddle and the calf's head, drawn as
  their inventory icons (tools/items/voxel_icons.py) and as box models for the
  ground (assets/models/voxel_items_cattle.json).

Run from the repository root: python3 -I tools/items/cattle_art.py [SHEET.png]
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bee_raider_art as art   # noqa: E402
import voxel_icons   # noqa: E402
from moor_art import Grid   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_cattle.json"
CREAM = [(168, 160, 150), (212, 204, 194), (240, 234, 226)]
ROPE = [(196, 164, 110), (178, 146, 94), (208, 178, 126)]
KNOT = (152, 120, 74)
WOOD = [(182, 134, 84), (170, 122, 74), (192, 144, 94)]
WORN = (212, 170, 118)
BOW = [(128, 90, 56), (118, 82, 50)]
BARK = [(150, 116, 78), (138, 104, 68), (162, 128, 88)]
GRASS = [(168, 158, 92), (152, 142, 78), (184, 172, 108)]
RED = [(158, 78, 46), (146, 70, 40), (170, 88, 54)]
MUZZLE = (222, 188, 160)
DARK = (44, 32, 28)


def pick(cols, x, y, z):
    v = 2166136261
    for k in (x, y, z):
        v = ((v ^ (k & 0xffffffff)) * 16777619) & 0xffffffff
    return cols[(v >> 5) % len(cols)]


def rope_line(g, pts, r=0.8):
    """A twisted rope through the points: a light and a dark strand by turns."""
    n = 0
    for a, b in zip(pts, pts[1:]):
        steps = int(max(abs(b[i] - a[i]) for i in range(3)) * 2) + 1
        for i in range(steps):
            t = i / float(steps)
            c = [a[k] + (b[k] - a[k]) * t for k in range(3)]
            n += 1
            for dx in (0, 1):
                for dy in (0, 1):
                    for dz in (0, 1):
                        col = ROPE[1] if (n // 2 + dx + dz) % 3 == 0 else pick(ROPE, n, dx, dz)
                        g.put(round(c[0]) + dx, round(c[1]) + dy, round(c[2]) + dz, col)


def halter():
    """Lying flat: the nose loop, the bigger head loop, a knot between and a coiled lead."""
    g = Grid(0.02)
    ring = lambda cx, cz, rx, rz, y=0: [(cx + rx * math.cos(a * math.pi / 12), y, cz + rz * math.sin(a * math.pi / 12)) for a in range(25)]
    rope_line(g, ring(0, 0, 5, 6))
    rope_line(g, ring(14, 0, 8, 8))
    for x in range(4, 8):
        for z in range(-1, 3):
            for y in range(0, 3):
                g.put(x, y, z, KNOT if (x + y + z) % 2 else ROPE[1])
    rope_line(g, [(6, 0, 2), (4, 0, 9), (8, 0, 14)])
    for k in range(3):
        rope_line(g, ring(14, 15, 7 - (k == 2), 5 - (k == 2), k * 2))
    return g


def yoke():
    """A carved single yoke stood up: a beam bent down at both ends, a hollow
    for the neck rubbed pale, notches for the traces, and a bent bow below."""
    g = Grid(0.03)
    for x in range(-15, 16):
        lift = round(6 * math.cos(x / 15.0 * math.pi / 2) ** 0.8) if abs(x) < 15 else 0
        thick = 4 if abs(x) < 12 else 3
        for y in range(thick):
            for z in range(-2, 2):
                col = pick(WOOD, x, y, z)
                if y == 0 and abs(x) < 6:
                    col = WORN
                if abs(x) == 13:
                    if z in (-2, 1) or y in (0, thick - 1):
                        continue
                    col = BOW[1]
                g.put(x, 14 + lift + y, z, col)
    for x in range(-7, 8):
        for z in (-1, 0):
            d = round(math.sqrt(max(0, 49 - x * x)) * 0.8)
            for y in range(7 - d, 10 - d if abs(x) < 6 else 9):
                g.put(x, y, z, pick(BOW, x, y, z))
    for s in (-1, 1):
        for y in range(7, 21):
            for z in (-1, 0):
                for w in (0, 1):
                    g.put(s * 7 - (w if s > 0 else -w), y, z, pick(BOW, s, y, z))
    return g


def saddle():
    """A pack saddle stood up: two crossed pairs of poles, a rail along each
    side, a grass pad under them and a coiled rope girth."""
    g = Grid(0.03)
    for z in range(-10, 11):
        for x in range(-9, 10):
            y = 5 - (abs(x) * abs(x)) // 16
            for d in (0, 1):
                if (x * 7 + z * 5) % 11 == 0 and d == 1:
                    continue
                g.put(x, y + d, z, pick(GRASS, x // 4, d, z))
    for z0 in (-8, 6):
        for s in (-1, 1):
            for i in range(-10, 11):
                x, y = s * i, 13 + i
                for dx in (0, 1):
                    for dy in (0, 1):
                        for dz in (0, 1):
                            g.put(x + dx, y + dy - 1, z0 + dz + (s > 0), pick(WOOD if (i // 3) % 2 else BARK, i, 0, z0))
        for x in range(-2, 4):
            for y in range(11, 16):
                for z in range(z0 - 1, z0 + 4):
                    if (x in (-2, 3)) + (y in (11, 15)) < 2:
                        g.put(x, y, z, ROPE[(x + y) % 3])
    for s in (-9, 8):
        for z in range(-12, 13):
            for dx in (0, 1):
                for dy in (0, 1):
                    g.put(s + dx, 6 + dy, z, pick(BARK, dx, dy, z // 3))
    for k in range(3):
        rope_line(g, [(13 + 3 * math.cos(a * math.pi / 8), k * 2, 3 * math.sin(a * math.pi / 8)) for a in range(17)])
    return g


def calf():
    """The live calf item: a small red calf standing, big head, no horns."""
    g = Grid(0.03)
    def block(x0, x1, y0, y1, z0, z1, cols):
        for x in range(x0, x1):
            for y in range(y0, y1):
                for z in range(z0, z1):
                    g.put(x, y, z, pick(cols, x, y, z) if isinstance(cols, list) else cols)
    for x in (0, 11):
        for z in (0, 4):
            block(x, x + 2, 1, 9, z, z + 2, RED)
            block(x, x + 2, 0, 1, z, z + 2, DARK)
    block(0, 13, 8, 15, 0, 6, RED)
    block(12, 16, 12, 18, 1, 5, RED)
    block(14, 20, 15, 22, 0, 6, RED)
    block(20, 23, 15, 19, 1, 5, RED)
    block(22, 24, 15, 19, 1, 5, MUZZLE)
    block(24, 25, 17, 18, 2, 4, DARK)
    for z in (-1, 6):
        g.put(18, 19, 0 if z < 0 else 5, DARK)
        g.put(18, 20, 0 if z < 0 else 5, DARK)
    block(14, 16, 19, 21, -3, 0, RED)
    block(14, 16, 19, 21, 6, 9, RED)
    block(-1, 0, 7, 14, 2, 4, RED)
    block(-1, 0, 5, 7, 2, 4, DARK)
    return g


MODELS = {"rope_halter": halter, "ox_yoke": yoke, "pack_saddle": saddle, "aurochs_calf": calf}


def main():
    art.recolour_image(art.ENT + "surface_coat_wolf.png", art.ENT + "surface_coat_cattle.png", CREAM, True)
    boxes = {"_about": "The rope halter, the ox yoke, the pack saddle and the calf, from the same cells as their icons (tools/items/cattle_art.py). Merged over voxel_items.json by VoxelItems."}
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
        sheet = Image.new("RGBA", (16 + 260 * len(made), 400), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, (key, label) in enumerate([("rope_halter", "Rope halter"), ("ox_yoke", "Yoke"), ("pack_saddle", "Pack saddle"), ("aurochs_calf", "Calf (item)")]):
            sheet.alpha_composite(voxel_icons.render(made[key], size=240, ss=2, lay=False), (16 + 260 * n, 8))
            dr.text((100 + 260 * n, 252), label, fill=(40, 34, 28, 255))
            sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, key + ".png")).convert("RGBA").resize((128, 128), Image.NEAREST), (72 + 260 * n, 268))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
