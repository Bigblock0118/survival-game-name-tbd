"""Art for the wildwood's items (asked for by Kyle, 2026-12-23: real icons in
place of the first draft's recoloured acorns and elm bark):

    python3 tools/items/wildwood_items.py [SHEET.png]

  beech_nuts   a handful of small three-sided nuts, glossy chestnut brown,
               with two bristly husks split open in four
  crab_apples  five small wild apples, yellow-green with a red cheek
  wild_cherries  small dark cherries in pairs on their long stalks
  linden_bast  a hank of long pale inner-bark strips wound into a loose coil
               and tied, as lime bast was kept

Each model is a set of voxels. From them this writes the 64 px inventory icon
(tools/items/voxel_icons.py, the look of the other voxel icons) and the ground
model, two lines in assets/models/voxel_items_more.json (one entry a line),
so the item lying in the world is the model of its icon.
The beech mast plant's textures are still recoloured from the oak's acorns.
Run tools/ground/write_ground_spots.gd afterwards.
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
TEX = os.path.join(ROOT, "assets", "textures")
MORE = os.path.join(ROOT, "assets", "models", "voxel_items_more.json")

NUT = [(124, 70, 34), (108, 58, 28), (140, 82, 40)]
NUT_EDGE = [(168, 108, 56), (156, 98, 50)]
NUT_BASE = (196, 160, 104)
HUSK = [(138, 104, 62), (122, 90, 52), (150, 116, 72)]
HUSK_IN = [(206, 178, 128), (192, 164, 114)]
BRISTLE = [(104, 76, 44), (92, 66, 38)]
BAST = [(234, 216, 172), (220, 200, 154), (242, 228, 190), (208, 186, 140)]
BAST_EDGE = [(164, 132, 96), (150, 120, 86)]
TIE = [(176, 146, 98), (160, 130, 86)]


def put(cells, x, y, z, col):
    if y >= 0:
        cells[(x, y, z)] = col


def nut(cells, r, x0, z0, along_x, y0=0):
    """One beech nut lying on a face: three-sided, pointed at one end, 5 voxels long."""
    for i in range(5):
        # width of the triangle's base along the nut: point, swell, taper to the blunt base
        w = [1, 3, 3, 3, 2][i]
        for h in range(2 if w >= 3 else 1):
            ww = w - 2 * h
            for k in range(ww):
                off = k - ww // 2
                col = r.choice(NUT)
                if h == 1 or (ww == 1 and i > 0):
                    col = r.choice(NUT_EDGE)   # the ridge catches the light
                if i == 4:
                    col = NUT_BASE if h == 0 and k == ww // 2 else col   # the pale scar where it sat in the husk
                if along_x:
                    put(cells, x0 + i, y0 + h, z0 + off, col)
                else:
                    put(cells, x0 + off, y0 + h, z0 + i, col)


def husk(cells, r, x0, z0):
    """A husk split open in four lobes, pale inside, bristles outside."""
    for dx in range(-3, 4):
        for dz in range(-3, 4):
            d = max(abs(dx), abs(dz))
            diag = abs(abs(dx) - abs(dz))
            if d == 0:
                put(cells, x0, 0, z0, r.choice(HUSK_IN))
            elif d <= 2 and diag <= 1 and not (dx == 0 or dz == 0):
                # four lobes on the diagonals, curling up at their tips
                put(cells, x0 + dx, 0, z0 + dz, r.choice(HUSK_IN))
                if d == 2:
                    put(cells, x0 + dx, 1, z0 + dz, r.choice(HUSK))
            elif d == 3 and abs(dx) == abs(dz):
                put(cells, x0 + dx, 1, z0 + dz, r.choice(HUSK))
                put(cells, x0 + dx, 2, z0 + dz, r.choice(BRISTLE))
            elif d == 3 and diag == 1 and r.random() < 0.7:
                put(cells, x0 + dx, 1, z0 + dz, r.choice(BRISTLE))
            elif d == 1 and (dx == 0 or dz == 0):
                put(cells, x0 + dx, 0, z0 + dz, r.choice(HUSK))


def beech_nuts():
    r = random.Random(7)
    cells = {}
    husk(cells, r, 4, 5)
    husk(cells, r, 21, 16)
    nut(cells, r, 9, 3, True)
    nut(cells, r, 16, 6, False)
    nut(cells, r, 8, 10, True)
    nut(cells, r, 2, 12, False)
    nut(cells, r, 12, 15, True)
    nut(cells, r, 20, 3, True)
    nut(cells, r, 6, 18, True)
    return cells, 0.004   # 4 mm voxels: a nut is about 2 cm long


def linden_bast():
    """Strips wound into an oval coil, a couple of ends hanging out, tied across."""
    r = random.Random(11)
    cells = {}
    cx, cz, ax, az = 18.0, 11.0, 15.0, 8.0
    for ring in range(4):
        rx, rz = ax - ring * 1.6, az - ring * 1.5
        col_ring = BAST[ring % len(BAST)]
        steps = 220
        for s in range(steps):
            t = s / steps * math.tau
            x = int(round(cx + rx * math.cos(t)))
            z = int(round(cz + rz * math.sin(t)))
            y = 1 if (ring % 2 == 1) else 0
            col = col_ring if r.random() < 0.8 else r.choice(BAST)
            if r.random() < 0.06:
                col = r.choice(BAST_EDGE)   # a shred of outer bark left on
            put(cells, x, y, z, col)
            if ring in (0, 2) and r.random() < 0.5:
                put(cells, x, y + 1, z, r.choice(BAST))
    # Two loose ends trailing off the coil.
    for i in range(9):
        put(cells, 33 + i // 2, 0, 12 + i, r.choice(BAST))
        put(cells, 2 - i // 3, 0, 9 - i, r.choice(BAST))
    # The tie across one side.
    for z in range(1, 9):
        for x in (17, 18):
            put(cells, x, 2, z, r.choice(TIE))
    for x in (17, 18):
        put(cells, x, 1, 1, TIE[0])
        put(cells, x, 1, 8, TIE[0])
    return cells, 0.006   # the hank is about 22 cm across


APPLE = [(176, 186, 70), (190, 196, 84), (162, 172, 60)]
APPLE_FLUSH = [(196, 96, 52), (206, 122, 58)]
CHERRY = [(128, 18, 30), (150, 26, 36), (108, 14, 28)]
CHERRY_SHINE = (214, 96, 96)
STALK = [(96, 110, 52), (84, 96, 46)]


def ball(cells, r, cx, cz, rad, cols, flush=None, shine=None, y0=0):
    """A round fruit sitting on the ground, `rad` voxels in radius."""
    n = int(math.ceil(rad))
    for y in range(0, 2 * n + 1):
        for x in range(-n, n + 1):
            for z in range(-n, n + 1):
                if x * x + (y - rad + 0.5) ** 2 + z * z <= rad * rad:
                    col = r.choice(cols)
                    if flush and x + z > 0.6 * rad and y >= rad * 0.5:
                        col = r.choice(flush)   # the cheek the sun reddened
                    put(cells, cx + x, y0 + y, cz + z, col)
    if shine:
        put(cells, cx - 1, y0 + int(2 * rad - 1), cz - 1, shine)
    return y0 + int(round(2 * rad))


def crab_apples():
    """Five small wild apples, yellow-green with a red cheek, each with its short stalk."""
    r = random.Random(41)
    cells = {}
    for cx, cz, rad in ((4, 4, 3.2), (12, 5, 2.9), (8, 11, 3.2), (16, 12, 2.7), (2, 13, 2.6)):
        top = ball(cells, r, cx, cz, rad, APPLE, APPLE_FLUSH)
        put(cells, cx, top - 1, cz, (92, 70, 40))
        put(cells, cx, top, cz, (92, 70, 40))
    return cells, 0.005


def wild_cherries():
    """Small dark cherries in pairs, their long stalks joined."""
    r = random.Random(43)
    cells = {}
    for ax, az, bx, bz in ((3, 3, 9, 5), (14, 3, 17, 9), (4, 11, 10, 13), (15, 15, 9, 18)):
        ball(cells, r, ax, az, 2.0, CHERRY, None, CHERRY_SHINE)
        ball(cells, r, bx, bz, 2.0, CHERRY, None, CHERRY_SHINE)
        steps = max(abs(bx - ax), abs(bz - az))
        for i in range(steps + 1):   # the stalks arch over between the two
            f = i / float(steps)
            put(cells, int(round(ax + (bx - ax) * f)), 4 + int(round(2.5 * math.sin(math.pi * f))), int(round(az + (bz - az) * f)), r.choice(STALK))
    return cells, 0.004


def to_cells(cells, v):
    return {"v": v, "o": [0.0, 0.0, 0.0], "c": [[x, y, z, c[0], c[1], c[2]] for (x, y, z), c in sorted(cells.items())]}


def to_boxes(cells, v):
    """Ground model: one box a run of same-coloured voxels along x, centred, base at y = 0."""
    xs = [k[0] for k in cells]
    zs = [k[2] for k in cells]
    cx = (min(xs) + max(xs) + 1) / 2.0
    cz = (min(zs) + max(zs) + 1) / 2.0
    out = []
    done = set()
    for (x, y, z) in sorted(cells, key=lambda k: (k[1], k[2], k[0])):
        if (x, y, z) in done:
            continue
        c = cells[(x, y, z)]
        x1 = x
        while (x1 + 1, y, z) in cells and cells[(x1 + 1, y, z)] == c and (x1 + 1, y, z) not in done:
            x1 += 1
        for xi in range(x, x1 + 1):
            done.add((xi, y, z))
        out.append([round((x - cx) * v, 4), round(y * v, 4), round((z - cz) * v, 4),
                    round((x1 + 1 - cx) * v, 4), round((y + 1) * v, 4), round((z + 1 - cz) * v, 4), c[0], c[1], c[2]])
    return out


def recolour(src, dst, mul, lift=0.0):
    im = np.asarray(Image.open(os.path.join(TEX, src + ".png")).convert("RGBA")).astype(np.float32)
    rgb = im[..., :3] * np.array(mul) + lift
    out = np.dstack([np.clip(rgb, 0, 255), im[..., 3]])
    Image.fromarray(out.astype(np.uint8), "RGBA").save(os.path.join(TEX, dst + ".png"))


def write_more(models):
    """Set our entries in voxel_items_more.json, keeping its one-entry-a-line layout."""
    with open(MORE) as f:
        more = json.load(f)
    more.update(models)
    keys = list(more)
    with open(MORE, "w") as f:
        f.write("{\n")
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(more[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


def main():
    icons = {}
    models = {}
    for name, (cells, v) in (("beech_nuts", beech_nuts()), ("linden_bast", linden_bast()),
                             ("crab_apples", crab_apples()), ("wild_cherries", wild_cherries())):
        icons[name] = voxel_icons.render(to_cells(cells, v), lay=False, pitch=math.radians(38))
        icons[name].save(os.path.join(TEX, "items", name + ".png"))
        models[name] = to_boxes(cells, v)
        print("wrote", name, len(cells), "voxels,", len(models[name]), "boxes")
    write_more(models)
    recolour("entities/plant_oak_acorns", "entities/plant_beech_mast", (1.0, 0.74, 0.6))
    for i in (1, 2):
        recolour("entities/plant_oak_acorns_mature_%d" % i, "entities/plant_beech_mast_mature_%d" % i, (1.0, 0.74, 0.6))
    # Fallen fruit under the fruit trees, first draft: the acorn pictures recoloured.
    for plant, mul in (("crab_apple_fall", (1.5, 1.75, 0.6)), ("cherry_fall", (1.2, 0.3, 0.45))):
        recolour("entities/plant_oak_acorns", "entities/plant_%s" % plant, mul)
        for i in (1, 2):
            recolour("entities/plant_oak_acorns_mature_%d" % i, "entities/plant_%s_fruiting_%d" % (plant, i), mul)
    if len(sys.argv) > 1:
        cell = 320
        sheet = Image.new("RGBA", (cell * len(icons), cell + 30), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(icons):
            sheet.alpha_composite(icons[name].resize((cell - 32, cell - 32), Image.NEAREST), (n * cell + 16, 8))
            d.text((n * cell + 14, cell + 6), name, fill=(230, 226, 214, 255))
        sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
