"""Voxel art for fish drying frames, stockfish and the beach seine (asked for
by Kyle, 2026-12-24; FishFrames, Seines).

- Stockfish (`stockfish`): a whole fish dried hard, flat and pale grey-beige,
  its tail fork and the hole of the gills dark.
- The fish frames as items (`fish_frame_small`, `fish_frame`,
  `fish_frame_tall`): their poles bundled and lashed, three, five or eight
  of them, the forked post tops showing.
- The beach seine (`beach_seine`): the net rolled up between its two
  hauling staffs, birch bark floats and stone sinkers showing.

Box models of the items lying on the ground are merged into
assets/models/voxel_items_more.json (one entry a line, kept sorted), and
their 64 px icons (assets/textures/items/<id>.png) are rendered from them
with tools/items/voxel_icons.py, in the look of the other voxel icons.

Run from the repository root:
    python3 -I tools/items/fish_frames_art.py [SHEET.png]
then `godot --headless --path . --import`.
"""
import json
import math
import os
import random
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import voxel_icons  # noqa: E402

ITEMS = "assets/textures/items/"
OUT = "assets/models/voxel_items_more.json"

POLE = [(122, 92, 66), (96, 72, 52), (144, 108, 72)]
POLE_END = (176, 140, 98)
CORD = [(196, 164, 112), (164, 132, 86)]
STOCK = [(200, 194, 178), (186, 180, 164), (214, 208, 192)]
STOCK_D = (132, 126, 112)
BIRCH = [(226, 218, 200), (226, 218, 200), (110, 102, 94)]
STONE = [(164, 162, 156), (140, 138, 132)]


def pick(r, col):
    return r.choice(col) if isinstance(col, list) else col


def to_boxes(cells, v):
    xs = [k[0] for k in cells]
    zs = [k[2] for k in cells]
    ox = (min(xs) + max(xs) + 1) / 2.0
    oz = (min(zs) + max(zs) + 1) / 2.0
    y0 = min(k[1] for k in cells)
    out = []
    for (x, y, z), c in sorted(cells.items()):
        out.append([round((x - ox) * v, 4), round((y - y0) * v, 4), round((z - oz) * v, 4),
                    round((x - ox + 1) * v, 4), round((y - y0 + 1) * v, 4), round((z - oz + 1) * v, 4)] + list(c))
    return out


def stockfish():
    """A dried fish lying flat, 1 cm cells: narrow at the tail, widest behind
    the head, a little twisted as it dried."""
    r = random.Random(5)
    v = 0.01
    cells = {}
    n = 30
    for i in range(n):
        t = i / (n - 1)
        half = 0.8 + 3.4 * math.sin(min(t / 0.7, 1.0) * math.pi / 2)
        if t > 0.85:
            half *= 1.0 - (t - 0.85) * 2.0
        lift = 1 if 0.3 < t < 0.6 else 0
        for z in range(-int(round(half)), int(round(half)) + 1):
            col = pick(r, STOCK)
            if abs(z) == int(round(half)):
                col = STOCK_D
            cells[(i, lift, z)] = col
    for z in (-3, -2, 2, 3):   # the tail fork
        cells[(-1, 0, z)] = STOCK_D
        cells[(-2, 0, z + (1 if z > 0 else -1))] = STOCK_D
    cells[(n - 5, 1, 1)] = (60, 56, 50)   # the gill slit
    cells[(n - 5, 1, -1)] = (60, 56, 50)
    return to_boxes(cells, v)


def pole_bundle(count, length, seed):
    """`count` poles lying side by side, lashed near each end; forked tops."""
    r = random.Random(seed)
    v = 0.03
    cells = {}
    n = int(length / v)
    rows = []
    for k in range(count):
        rows.append((k % 4, k // 4))
    for k, (zi, yi) in enumerate(rows):
        z = zi * 2 - 3
        y = yi * 2
        off = r.randint(-1, 1)
        for i in range(off, n + off):
            for dz in (0, 1):
                for dy in (0, 1):
                    cells[(i, y + dy, z + dz)] = pick(r, POLE)
        cells[(n + off, y + 1, z)] = POLE_END
        cells[(n + off, y + 1, z + 1)] = POLE_END
        if k < 2:   # the forked post tops
            cells[(n + off + 1, y + 1, z)] = pick(r, POLE)
            cells[(n + off + 1, y, z + 1)] = pick(r, POLE)
    top = max(c[1] for c in cells) + 1
    for i in (int(n * 0.2), int(n * 0.8)):
        for z in range(-4, 5):
            for y in range(-1, top + 1):
                if (i, y, z) not in cells and (abs(z) == 4 or y in (-1, top)):
                    cells[(i, y, z)] = pick(r, CORD)
    return to_boxes(cells, v)


def seine_bundle():
    """The seine rolled up between its two staffs, floats and sinkers showing."""
    r = random.Random(17)
    v = 0.02
    cells = {}
    n = 46
    for i in range(n):
        for z in (-4, 3):
            cells[(i, 0, z)] = pick(r, POLE)
            cells[(i, 1, z)] = pick(r, POLE)
    for i in range(6, n - 6):
        rad = 4.2 * math.sin((i - 6) / (n - 12) * math.pi) ** 0.4
        for z in range(-6, 6):
            for y in range(0, 9):
                d = math.hypot((z + 0.5) / 1.5, (y - 3.5) / 1.0)
                if d <= rad / 1.3:
                    cells[(i, y + 1, z)] = pick(r, CORD) if (i + y + z) % 3 else (150, 120, 78)
    for i in (12, 23, 34):
        for z in range(-3, 3):
            cells[(i, 9, z)] = pick(r, BIRCH)
    for i in (17, 29):
        for z in (5, 6):
            cells[(i, 1, z)] = pick(r, STONE)
            cells[(i, 2, z)] = pick(r, STONE)
    return to_boxes(cells, v)


def items():
    return {
        "beach_seine": seine_bundle(),
        "fish_frame": pole_bundle(5, 1.0, 2),
        "fish_frame_small": pole_bundle(3, 0.8, 1),
        "fish_frame_tall": pole_bundle(8, 1.2, 3),
        "stockfish": stockfish(),
    }


def boxes_to_cells(boxes):
    v = round(boxes[0][3] - boxes[0][0], 4)
    xs = [b[0] for b in boxes]
    zs = [b[2] for b in boxes]
    mx, mz = min(xs), min(zs)
    c = [[round((b[0] - mx) / v), round(b[1] / v), round((b[2] - mz) / v)] + list(b[6:9]) for b in boxes]
    return {"v": v, "o": [0.0, 0.0, 0.0], "c": c}


def merge(it):
    """Put the entries into voxel_items_more.json, one a line: an entry
    already there keeps its line, a new one goes before the first entry
    whose name sorts after it, so other branches' lines stay put."""
    with open(OUT) as f:
        lines = f.read().rstrip("\n").split("\n")
    body = [l.rstrip(",") for l in lines[2:-1]]
    keys = [json.loads("{" + l + "}").popitem()[0] for l in body]
    for k in sorted(it):
        line = "  %s: %s" % (json.dumps(k), json.dumps(it[k], separators=(",", ":")))
        if k in keys:
            body[keys.index(k)] = line
            continue
        at = next((i for i, o in enumerate(keys) if o > k), len(keys))
        body.insert(at, line)
        keys.insert(at, k)
    with open(OUT, "w") as f:
        f.write(lines[0] + "\n" + lines[1].rstrip(",") + ",\n")
        f.write(",\n".join(body) + "\n}\n")


def main():
    it = items()
    merge(it)
    icons = []
    for k, bx in it.items():
        img = voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(38))
        img.save(ITEMS + k + ".png")
        icons.append(img)
    if len(sys.argv) > 1:
        s = Image.new("RGBA", (256 * len(icons), 256), (70, 74, 90, 255))
        for i, im in enumerate(icons):
            s.alpha_composite(im.resize((256, 256), Image.NEAREST), (i * 256, 0))
        s.convert("RGB").save(sys.argv[1])
    print("fish frame art written")


if __name__ == "__main__":
    main()
