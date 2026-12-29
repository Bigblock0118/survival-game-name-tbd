"""Chunky voxel art for peas, lentils and farm flax seed (Block, 2026-12-28).

Each item is a list of small boxes, built as cells of 0.4 cm. From them this
script writes the 64x64 inventory icons (`assets/textures/items/<id>.png`,
drawn by tools/items/voxel_icons.py) and the ground models
(`assets/models/voxel_items_pulses.json`, boxes in metres, centred on x and z,
base at y = 0), so an item lying in the world is the model of its icon.

usage (from the repository root): python3 tools/items/pulse_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402
from PIL import Image, ImageDraw  # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_pulses.json"
CELL = 0.004   # metres


# One seed or pea as cell offsets: a knocked-corner ball, or a flat lens.
def ball(r):
    out = []
    for x in range(-r, r + 1):
        for y in range(-r, r + 1):
            for z in range(-r, r + 1):
                if x * x + y * y + z * z <= r * r + r * 0.6:
                    out.append((x, y, z))
    return out


PEA_SHAPE = ball(3)
WILD_PEA_SHAPE = [c for c in ball(3) if abs(c[0]) + abs(c[1]) + abs(c[2]) <= 4]
LENTIL_SHAPE = [(x, y, z) for x in range(-3, 4) for y in range(0, 2) for z in range(-3, 4)
                if x * x + z * z <= (11 if y == 0 else 5)]
FLAX_SHAPE = [(x, 0, z) for x in range(-2, 3) for z in range(-1, 2) if not (abs(x) == 2 and abs(z) == 1)]


def heap(seed, shape, n, radius, cols, lift=1.0):
    """n seeds of `shape` in a low heap of `radius` cells, set apart enough that
    each one reads; higher in the middle. Returns {cell: colour}."""
    r = random.Random(seed)
    cells = {}
    spots = []
    golden = math.pi * (3.0 - math.sqrt(5.0))
    for i in range(n):
        a = i * golden + r.uniform(-0.25, 0.25)
        d = radius * math.sqrt((i + 0.4) / n)
        x, z = int(round(d * math.cos(a))), int(round(d * math.sin(a) * 0.85))
        y = int(round((radius - d) * 0.3 * lift))
        spots.append((y, x, z))
    for y, x, z in sorted(spots):
        col = r.choice(cols)
        turn = r.random() < 0.5
        top = max(c[1] for c in shape)
        low = min(c[1] for c in shape)
        for cx, cy, cz in shape:
            if turn:
                cx, cz = cz, cx
            shade = 1.0
            if cy == top and cx <= 0 and cz <= 1:
                shade = 1.18   # one lit crown per seed
            elif cy == low and top > low:
                shade = 0.72
            cells[(x + cx, y + cy, z + cz)] = tuple(min(255, int(c * shade)) for c in col)
    floor = min(k[1] for k in cells)
    return {(k[0], k[1] - floor, k[2]): v for k, v in cells.items()}


ITEMS = {
    "wild_peas": heap(11, WILD_PEA_SHAPE, 12, 13, [(128, 108, 64), (104, 84, 50), (148, 128, 76)]),
    "peas": heap(12, PEA_SHAPE, 12, 14, [(184, 182, 72), (164, 172, 66), (202, 196, 90)]),
    "peas_boiled": heap(13, PEA_SHAPE, 14, 12, [(122, 170, 56), (142, 188, 66), (106, 152, 50)], 1.7),
    "wild_lentils": heap(14, LENTIL_SHAPE, 12, 13, [(104, 64, 40), (78, 46, 30), (126, 82, 50)]),
    "lentils": heap(15, LENTIL_SHAPE, 13, 14, [(204, 118, 50), (182, 100, 42), (224, 142, 66)]),
    "lentils_boiled": heap(16, LENTIL_SHAPE, 17, 12, [(150, 100, 50), (132, 84, 42), (170, 116, 60)], 1.7),
    "farm_flax_seed": heap(17, FLAX_SHAPE, 22, 12, [(186, 128, 52), (158, 102, 40), (210, 158, 78)]),
}


def model(cells):
    xs = [k[0] for k in cells]
    ys = [k[1] for k in cells]
    zs = [k[2] for k in cells]
    mx, my, mz = min(xs), min(ys), min(zs)
    nx, nz = max(xs) - mx + 1, max(zs) - mz + 1
    return {"v": CELL, "o": [-nx * CELL / 2, 0.0, -nz * CELL / 2],
            "c": [[k[0] - mx, k[1] - my, k[2] - mz] + list(col) for k, col in sorted(cells.items())]}


def boxes(cells):
    """Cells joined into boxes along x (the ground model's format)."""
    m = model(cells)
    have = {(c[0], c[1], c[2]): (c[3], c[4], c[5]) for c in m["c"]}
    out = []
    for k in sorted(have, key=lambda k: (k[1], k[2], k[0])):
        if k not in have:
            continue
        col = have.pop(k)
        x1 = k[0] + 1
        while have.get((x1, k[1], k[2])) == col:
            del have[(x1, k[1], k[2])]
            x1 += 1
        o = m["o"]
        out.append([round(o[0] + k[0] * CELL, 4), round(k[1] * CELL, 4), round(o[2] + k[2] * CELL, 4),
                    round(o[0] + x1 * CELL, 4), round((k[1] + 1) * CELL, 4), round(o[2] + (k[2] + 1) * CELL, 4)] + list(col))
    return out


def main():
    sheet = sys.argv[1] if len(sys.argv) > 1 else None
    icons = {}
    for item, cells in ITEMS.items():
        icons[item] = voxel_icons.render(model(cells), yaw=math.radians(35), pitch=math.radians(38), lay=False)
        icons[item].save(os.path.join(ICON_DIR, item + ".png"))
    with open(BOX_FILE, "w") as f:
        f.write("{\n")
        keys = list(ITEMS)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(boxes(ITEMS[k]), separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    if sheet:
        img = Image.new("RGBA", (len(icons) * 140, 160), (48, 40, 32, 255))
        d = ImageDraw.Draw(img)
        for i, (item, ic) in enumerate(icons.items()):
            img.alpha_composite(ic.resize((128, 128), Image.NEAREST), (i * 140 + 6, 6))
            d.text((i * 140 + 8, 140), item, fill=(230, 220, 200, 255))
        img.save(sheet)
    print("%d icons and ground models" % len(icons))


if __name__ == "__main__":
    main()
