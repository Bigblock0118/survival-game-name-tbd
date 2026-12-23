"""Voxel art for what the granite moor gives (the moor's first draft, 2026-12-23):
heather, bilberries, gorse, bracken, cotton grass, the heather and bracken
beds the peat turf, black tin sand and washed tin stone.

Each model is a grid of small cells, y up, lying on the ground. From them this
script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn by
    tools/items/voxel_icons.py (the same three-quarter view as the tool icons), and
  - the ground models, `assets/models/voxel_items_moor.json`: boxes in metres
    ([x0, y0, z0, x1, y1, z1, r, g, b], centred on x and z, base at y = 0), in
    the format of voxel_items.json, so an item lying in the world is the model
    of its icon (VoxelItems.VOXEL_MOOR).

Run from the repository root: python3 -I tools/items/moor_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from PIL import Image   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_moor.json"

STEM = [(96, 70, 50), (84, 60, 44), (110, 82, 58)]
HEATH_LEAF = [(74, 98, 62), (62, 86, 54), (88, 110, 70)]
HEATH_FLOWER = [(156, 98, 150), (140, 84, 138), (174, 118, 164)]
BERRY = [(52, 58, 110), (40, 44, 88), (74, 84, 140), (34, 36, 70)]
BERRY_LEAF = [(86, 140, 62), (70, 122, 54)]
GORSE = [(58, 92, 50), (48, 78, 44), (70, 106, 58)]
GORSE_DEAD = [(128, 104, 70), (112, 90, 60)]
GORSE_FLOWER = [(236, 200, 52), (222, 180, 40)]
BRACKEN = [(92, 136, 58), (78, 120, 50), (108, 150, 66)]
BRACKEN_STALK = [(150, 132, 70), (134, 116, 60)]
COTTON = [(240, 238, 228), (226, 224, 212), (250, 250, 244)]
COTTON_STALK = [(128, 142, 78), (112, 126, 68)]
PEAT = [(58, 42, 32), (48, 34, 26), (68, 50, 38)]
PEAT_FIBRE = [(104, 82, 54), (88, 68, 46)]
TIE = [(170, 150, 96), (150, 132, 84)]


class Grid:
    def __init__(self, v):
        self.v = v
        self.c = {}

    def put(self, x, y, z, col):
        if y >= 0:
            self.c[(int(x), int(y), int(z))] = col

    def cells(self):
        xs = [k[0] for k in self.c]; zs = [k[2] for k in self.c]; ys = [k[1] for k in self.c]
        mx, my, mz = min(xs), min(ys), min(zs)
        nx, nz = max(xs) - mx + 1, max(zs) - mz + 1
        c = sorted([k[0] - mx, k[1] - my, k[2] - mz] + list(col) for k, col in self.c.items())
        return {"v": self.v, "o": [round(-nx * self.v / 2, 4), 0.0, round(-nz * self.v / 2, 4)], "c": c}

    def boxes(self):
        """One box per run of same-coloured cells along x."""
        d = self.cells()
        v = d["v"]; o = d["o"]
        out = []
        run = None
        for x, y, z, r, g, b in sorted(d["c"], key=lambda c: (c[1], c[2], c[0])):
            if run and run[1] == y and run[2] == z and run[3] == (r, g, b) and run[0][1] == x:
                run[0][1] = x + 1
                continue
            if run:
                out.append(run)
            run = [[x, x + 1], y, z, (r, g, b)]
        if run:
            out.append(run)
        return [[round(o[0] + a[0] * v, 4), round(y * v, 4), round(o[2] + z * v, 4),
                 round(o[0] + a[1] * v, 4), round((y + 1) * v, 4), round(o[2] + (z + 1) * v, 4), c[0], c[1], c[2]]
                for a, y, z, c in out]


def _pick(rnd, cols):
    return cols[rnd.randrange(len(cols))]


def _bundle(rnd, g, length, stems, spread, tip_from, stem_cols, tip_fn, tie_at=None):
    """Sprigs lying along x, tied near the butt: each a wandering line of cells
    that fans out and gets bushy toward its tip."""
    for s in range(stems):
        z0 = rnd.uniform(-1.2, 1.2)
        y0 = rnd.randrange(0, 3)
        fan = rnd.uniform(-spread, spread)
        lift = rnd.uniform(0.0, 0.12)
        n = length + rnd.randrange(-3, 3)
        for i in range(n):
            t = i / float(n)
            z = z0 + fan * t * t * 1.4
            y = y0 + lift * i
            if t < tip_from:
                g.put(i, y, round(z), _pick(rnd, stem_cols))
            else:
                bush = 1 if t < tip_from + 0.2 else 2
                for dz in range(-bush, bush + 1):
                    for dy in range(0, bush + 1):
                        if rnd.random() < 0.62:
                            g.put(i, y + dy, round(z) + dz, tip_fn(rnd, t))
    if tie_at is not None:
        for z in range(-2, 3):
            for y in range(0, 4):
                if (tie_at, y, z) in g.c or (tie_at, y - 1, z) in g.c or y == 0:
                    g.put(tie_at, y, z, _pick(rnd, TIE))


def heather():
    rnd = random.Random(4101)
    g = Grid(0.014)
    _bundle(rnd, g, 26, 9, 4.0, 0.42, STEM,
        lambda r, t: _pick(r, HEATH_FLOWER) if (t > 0.6 and r.random() < 0.55) else _pick(r, HEATH_LEAF), tie_at=5)
    return g


def gorse():
    rnd = random.Random(4102)
    g = Grid(0.018)
    def tip(r, t):
        k = r.random()
        if k < 0.1:
            return _pick(r, GORSE_FLOWER)
        return _pick(r, GORSE_DEAD) if k < 0.3 else _pick(r, GORSE)
    _bundle(rnd, g, 26, 8, 3.5, 0.3, GORSE_DEAD + STEM, tip, tie_at=None)
    # spines: single cells standing off the branches
    for (x, y, z) in list(g.c):
        if x > 8 and rnd.random() < 0.07:
            g.put(x, y + 1, z + rnd.choice((-1, 1)), _pick(rnd, GORSE))
    return g


def bilberries():
    rnd = random.Random(4103)
    g = Grid(0.012)
    for _ in range(70):
        a = rnd.uniform(0, math.tau)
        r = rnd.uniform(0, 5.0) ** 0.9
        x = round(math.cos(a) * r); z = round(math.sin(a) * r)
        y = 0
        while (x, y, z) in g.c:
            y += 1
        if y > 2:
            continue
        col = _pick(rnd, BERRY)
        g.put(x, y, z, col)
        if rnd.random() < 0.5:
            g.put(x + 1, y, z, col)
    for dx, dz in ((5, 1), (-4, -3)):
        for i in range(3):
            g.put(dx + i, 0, dz, _pick(rnd, BERRY_LEAF))
            g.put(dx + i, 0, dz + (1 if i == 1 else 0), _pick(rnd, BERRY_LEAF))
    return g


def _frond(rnd, g, x0, z0, length, ang, y):
    ca, sa = math.cos(ang), math.sin(ang)
    for i in range(length):
        t = i / float(length)
        px, pz = x0 + ca * i, z0 + sa * i
        g.put(round(px), y, round(pz), _pick(rnd, BRACKEN_STALK))
        if t < 0.25:
            continue
        w = round((1.0 - t) * length * 0.42) + 1
        if i % 2 == 0:
            for s in (-1, 1):
                for j in range(1, w + 1):
                    if rnd.random() < 0.9:
                        g.put(round(px - sa * j * s + ca * j * 0.25), y, round(pz + ca * j * s + sa * j * 0.25), _pick(rnd, BRACKEN))
                    if j < w - 1 and rnd.random() < 0.5:
                        g.put(round(px - sa * j * s + ca * (j * 0.25 + 1)), y, round(pz + ca * j * s + sa * (j * 0.25 + 1)), _pick(rnd, BRACKEN))


def bracken():
    rnd = random.Random(4104)
    g = Grid(0.016)
    _frond(rnd, g, 0, 0, 26, 0.12, 0)
    _frond(rnd, g, 1, 2, 24, -0.2, 1)
    _frond(rnd, g, -1, -2, 22, 0.42, 1)
    return g


def cotton_grass():
    rnd = random.Random(4105)
    g = Grid(0.012)
    for s in range(6):
        z0 = rnd.uniform(-1.5, 1.5)
        fan = rnd.uniform(-5.0, 5.0)
        n = 24 + rnd.randrange(-3, 3)
        for i in range(n):
            t = i / float(n)
            g.put(i, 0 if s < 4 else 1, round(z0 + fan * t * t), _pick(rnd, COTTON_STALK))
        cx, cz, cy = n, round(z0 + fan), (0 if s < 4 else 1)
        for dx in range(-1, 3):
            for dz in range(-2, 3):
                for dy in range(0, 3):
                    if abs(dx - 0.5) + abs(dz) + dy < 3.4 and rnd.random() < 0.85:
                        g.put(cx + dx, cy + dy, cz + dz, _pick(rnd, COTTON))
    for z in range(-2, 3):
        g.put(4, 0, z, _pick(rnd, TIE))
        g.put(4, 1, z, _pick(rnd, TIE))
    return g


def _heap(rnd, g, rx, rz, h, col_fn):
    for x in range(-rx, rx + 1):
        for z in range(-rz, rz + 1):
            d = math.hypot(x / float(rx), z / float(rz))
            if d > 1.0 + rnd.uniform(-0.12, 0.05):
                continue
            top = max(1, round(h * max(0.0, 1.0 - d * d) ** 0.5 + rnd.uniform(-0.6, 0.8)))
            for y in range(top):
                g.put(x, y, z, col_fn(rnd, y == top - 1))


def heather_bedding():
    rnd = random.Random(4106)
    g = Grid(0.02)
    _heap(rnd, g, 11, 8, 5, lambda r, top: (_pick(r, HEATH_FLOWER) if r.random() < 0.3 else _pick(r, HEATH_LEAF)) if top else _pick(r, STEM + HEATH_LEAF))
    return g


def bracken_bedding():
    rnd = random.Random(4107)
    g = Grid(0.02)
    _heap(rnd, g, 11, 8, 5, lambda r, top: _pick(r, BRACKEN) if (top and r.random() < 0.8) else _pick(r, BRACKEN_STALK + BRACKEN[:1]))
    return g


def peat_turf():
    rnd = random.Random(4108)
    g = Grid(0.02)
    for x in range(15):
        for y in range(5):
            for z in range(7):
                edge = (x in (0, 14)) + (y in (0, 4)) + (z in (0, 6))
                if edge >= 2 and rnd.random() < 0.3:
                    continue   # crumbled corners
                c = _pick(rnd, PEAT_FIBRE) if rnd.random() < 0.09 else _pick(rnd, PEAT)
                if y == 4:
                    c = tuple(min(255, int(ch * 1.12)) for ch in c)
                g.put(x, y, z, c)
    return g


TIN = [(34, 32, 34), (48, 44, 46), (24, 22, 24), (70, 62, 58)]
SAND = [(186, 170, 132), (170, 154, 118), (200, 186, 150)]


def tin_sand():
    rnd = random.Random(4109)
    g = Grid(0.012)
    _heap(rnd, g, 6, 5, 3, lambda r, top: _pick(r, TIN) if r.random() < 0.55 else _pick(r, SAND))
    return g


def tin_stone():
    rnd = random.Random(4110)
    g = Grid(0.012)
    _heap(rnd, g, 5, 4, 3, lambda r, top: (150, 140, 136) if (top and r.random() < 0.08) else _pick(r, TIN))
    return g


MODELS = {
    "heather": heather, "gorse": gorse, "bilberries": bilberries, "bracken": bracken, "cotton_grass": cotton_grass,
    "heather_bedding": heather_bedding, "bracken_bedding": bracken_bedding, "peat_turf": peat_turf, "tin_sand": tin_sand, "tin_stone": tin_stone,
}


def main():
    out = {"_about": "Box models of what the granite moor gives, for those items lying in the world (VoxelItems). Each box: [x0, y0, z0, x1, y1, z1, r, g, b], metres, y up, base at 0. Made by tools/items/moor_art.py with their icons; regenerate, don't hand-edit."}
    icons = []
    for name, fn in MODELS.items():
        g = fn()
        out[name] = g.boxes()
        icon = voxel_icons.render(g.cells(), lay=False)
        icon.save(os.path.join(ICON_DIR, name + ".png"))
        icons.append(icon)
        print(name, len(g.c), "cells,", len(out[name]), "boxes")
    with open(BOX_FILE, "w") as f:
        f.write("{\n")
        keys = list(out)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(out[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (len(icons) * 200, 200), (58, 46, 36, 255))
        for i, ic in enumerate(icons):
            big = ic.resize((192, 192), Image.NEAREST)
            sheet.alpha_composite(big, (i * 200 + 4, 4))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
