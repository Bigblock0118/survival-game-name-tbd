"""Voxel art for the simple waterwheel mill and post windmill (Block, 2026-12-21).

One source for every look of the two mills and their millstones:
- The full-size placed models, part by part, as cells (assets/models/mill_models.json,
  read by MillViews): the water mill's house and wheel, the windmill's trestle (post and
  cross-trees, fixed), buck (the body that turns into the wind) and sails (which spin).
  Each part's cells are relative to its pivot: the wheel's and the sails' hub, so the
  game only has to turn a node.
- The items lying on the ground, as cells in voxelized.json's format
  (assets/models/voxel_items_mills.json): the millstones, and the two mills as small
  bundled kits (the wheel or the sails lying on the millstones and planks).
- The item icons (assets/textures/items/<id>.png), rendered from the same cells with
  tools/items/voxel_icons.py, and preview sheets of the placed models when asked
  (--preview DIR).

Run from the repository root: python3 tools/items/mill_art.py [--preview DIR]
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402

V = 0.1   # cell size of the placed models, metres

# Colours (0-255, as the icons are drawn): speckled lists pick per cell.
PLANK = [(160, 128, 88), (150, 119, 81), (168, 136, 95), (154, 124, 84)]
PLANK_D = [(118, 92, 62), (110, 86, 58)]
POST = [(112, 86, 58), (104, 80, 54), (118, 92, 62)]
ROOF = [(124, 104, 70), (116, 97, 64), (132, 110, 74)]   # split shingles
AXLE = [(98, 76, 52), (92, 70, 48)]
CLOTH = [(214, 204, 182), (206, 196, 174), (220, 210, 188)]
STONE = [(152, 142, 128), (144, 134, 120), (160, 150, 136)]
STONE_D = [(118, 110, 100)]
DOOR = [(84, 64, 44)]
GRAIN = [(196, 168, 102), (186, 158, 94)]


def pick(col, k):
    if isinstance(col, tuple):
        return col
    h = abs((k[0] * 73856093) ^ (k[1] * 19349663) ^ (k[2] * 83492791))
    return col[h % len(col)]


class Grid:
    """Cells of size v keyed by integer (i, j, k); points in metres."""

    def __init__(self, v=V):
        self.v = v
        self.c = {}

    def put_pt(self, p, col):
        k = (math.floor(p[0] / self.v), math.floor(p[1] / self.v), math.floor(p[2] / self.v))
        self.c[k] = pick(col, k)

    def box(self, a, b, col):
        lo = [min(a[i], b[i]) for i in range(3)]
        hi = [max(a[i], b[i]) for i in range(3)]
        rng = [range(math.floor(lo[i] / self.v + 1e-6), max(math.floor(lo[i] / self.v + 1e-6) + 1, math.ceil(hi[i] / self.v - 1e-6))) for i in range(3)]
        for i in rng[0]:
            for j in rng[1]:
                for k in rng[2]:
                    self.c[(i, j, k)] = pick(col, (i, j, k))

    def clear(self, a, b):
        lo = [min(a[i], b[i]) for i in range(3)]
        hi = [max(a[i], b[i]) for i in range(3)]
        for k in list(self.c):
            p = [(k[i] + 0.5) * self.v for i in range(3)]
            if all(lo[i] <= p[i] <= hi[i] for i in range(3)):
                del self.c[k]

    def rod(self, a, b, r, col):
        n = max(2, int(math.dist(a, b) / (self.v * 0.4)) + 1)
        for s in range(n):
            t = s / (n - 1)
            p = [a[i] + (b[i] - a[i]) * t for i in range(3)]
            rr = max(r, self.v * 0.5)
            m = int(math.ceil(rr / self.v))
            for di in range(-m, m + 1):
                for dj in range(-m, m + 1):
                    for dk in range(-m, m + 1):
                        q = (p[0] + di * self.v, p[1] + dj * self.v, p[2] + dk * self.v)
                        if math.dist(q, p) <= rr + 1e-6:
                            self.put_pt(q, col)

    def cells(self):
        return [[k[0], k[1], k[2]] + list(c) for k, c in sorted(self.c.items())]


# --- the water mill ------------------------------------------------------------

R_WHEEL = 1.2


def water_house():
    """The little mill house on the bank: plank walls round the millstones, a
    shingled gable roof, a door away from the water; local +Z is the water side,
    the ground at y 0."""
    g = Grid()
    g.box((-0.7, 0.0, -0.7), (0.7, 1.3, 0.45), PLANK)
    for x in (-0.7, 0.6):   # corner posts
        for z in (-0.7, 0.35):
            g.box((x, 0.0, z), (x + 0.1, 1.4, z + 0.1), POST)
    g.box((-0.2, 0.0, -0.75), (0.2, 1.0, -0.65), DOOR)
    for step in range(6):   # gable roof, ridge along z
        y = 1.3 + step * 0.1
        w = 0.85 - step * 0.15
        if w <= 0:
            break
        g.box((-w, y, -0.8), (w, y + 0.1, 0.55), ROOF)
    g.box((-0.05, 1.3, -0.8), (0.05, 1.95, -0.7), PLANK_D)
    return g


def water_wheel():
    """The wheel about its hub (origin), the axle along local Z (toward the
    bank at -Z): two rims, crossed spokes, eight paddles across."""
    g = Grid()
    r = R_WHEEL
    for z in (-0.45, 0.35):
        for a in range(0, 360, 2):   # rims
            t = math.radians(a)
            for rr in (r - 0.12, r - 0.04):
                g.put_pt((rr * math.cos(t), rr * math.sin(t), z + 0.05), PLANK_D)
        for a in (0, 45, 90, 135):   # spokes
            t = math.radians(a)
            d = (math.cos(t), math.sin(t))
            g.rod((-d[0] * (r - 0.1), -d[1] * (r - 0.1), z + 0.05), (d[0] * (r - 0.1), d[1] * (r - 0.1), z + 0.05), 0.04, POST)
    for n in range(8):   # paddles
        t = math.radians(n * 45 + 22.5)
        d = (math.cos(t), math.sin(t))
        for s in range(9):
            rr = r - 0.35 + s * 0.05
            for z10 in range(-5, 5):
                g.put_pt((rr * d[0], rr * d[1], z10 * 0.1 + 0.05), PLANK)
    g.rod((0, 0, -1.25), (0, 0, 0.55), 0.09, AXLE)
    return g


def water_shaft():
    """A metre of axle, drawn between the house and a wheel set two blocks out
    (past a shallow edge): along local +Z from the origin."""
    g = Grid()
    g.rod((0, 0, 0.05), (0, 0, 0.95), 0.09, AXLE)
    return g


# --- the post windmill ---------------------------------------------------------

HUB_Y = 4.2
SAIL = 3.0


def wind_trestle():
    """The fixed part: two cross-trees on the ground, four quarter bars and the post."""
    g = Grid()
    g.box((-1.2, 0.0, -0.1), (1.2, 0.2, 0.1), POST)
    g.box((-0.1, 0.0, -1.2), (0.1, 0.2, 1.2), POST)
    for sx, sz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        g.rod((sx * 1.0, 0.2, sz * 1.0), (sx * 0.15, 1.3, sz * 0.15), 0.06, POST)
    g.box((-0.15, 0.0, -0.15), (0.15, 2.2, 0.15), POST)
    return g


def wind_buck():
    """The body that turns on the post (pivot at the post's foot): plank walls,
    a gable roof, a door and ladder at the back, the tail pole to turn it."""
    g = Grid()
    g.box((-0.9, 2.2, -1.0), (0.9, 4.6, 0.9), PLANK)
    for x in (-0.9, 0.8):
        for z in (-1.0, 0.8):
            g.box((x, 2.2, z), (x + 0.1, 4.6, z + 0.1), POST)
    g.box((-0.92, 3.3, -1.02), (0.92, 3.4, 0.92), PLANK_D)   # a rail round the middle
    g.box((-0.25, 2.3, -1.05), (0.25, 3.3, -0.95), DOOR)
    for step in range(10):   # gable roof, ridge front to back
        y = 4.6 + step * 0.1
        w = 1.0 - step * 0.11
        if w <= 0.05:
            break
        g.box((-w, y, -1.1), (w, y + 0.1, 1.0), ROOF)
    g.rod((0.0, 2.4, -1.05), (0.0, 0.5, -3.0), 0.07, POST)   # tail pole
    for s in range(5):   # ladder rungs up to the door
        y = 0.5 + s * 0.4
        z = -2.6 + s * 0.35
        g.box((-0.3, y, z), (0.3, y + 0.08, z + 0.08), POST)
    g.rod((-0.3, 0.4, -2.75), (-0.3, 2.3, -1.05), 0.04, POST)
    g.rod((0.3, 0.4, -2.75), (0.3, 2.3, -1.05), 0.04, POST)
    return g


def wind_sails():
    """Four cloth sails on lattice frames about the hub (origin), the
    windshaft along local Z (into the body at -Z)."""
    g = Grid()
    g.rod((0, 0, -0.35), (0, 0, 0.2), 0.12, AXLE)
    g.box((-0.18, -0.18, 0.1), (0.18, 0.18, 0.3), POST)
    for n in range(4):
        t = math.radians(n * 90 + 15)
        d = (math.cos(t), math.sin(t))
        side = (-d[1], d[0])
        g.rod((d[0] * 0.15, d[1] * 0.15, 0.2), (d[0] * SAIL, d[1] * SAIL, 0.2), 0.05, POST)   # the stock
        for s in range(int((SAIL - 0.7) / 0.05) + 1):
            rr = 0.7 + s * 0.05
            bar = abs((rr - 0.7) % 0.5) < 0.05 or rr > SAIL - 0.08
            for w10 in range(1, 8):
                w = w10 * 0.1
                p = (d[0] * rr + side[0] * w, d[1] * rr + side[1] * w, 0.25)
                g.put_pt(p, POST if (bar or w10 == 7) else CLOTH)
    return g


# --- millstones ----------------------------------------------------------------


def millstones(v=0.03):
    """The two stones stacked, the runner on the bedstone, the eye in the middle."""
    g = Grid(v)
    r = 0.3
    for layer, (y0, y1) in enumerate(((0.0, 0.1), (0.11, 0.2))):
        for i in range(-12, 12):
            for k in range(-12, 12):
                x = (i + 0.5) * v
                z = (k + 0.5) * v
                d = math.hypot(x, z)
                if d <= r and not (layer == 1 and d < 0.05):
                    for j in range(int(y0 / v), max(int(y0 / v) + 1, int(round(y1 / v)))):
                        g.c[(i, j, k)] = pick(STONE_D if d > r - v * 1.2 or (layer == 0 and j == int(y1 / v) - 1 and False) else STONE, (i, j, k))
    return g


# --- export --------------------------------------------------------------------


SEEN = 0.66   # VoxelItems.SEEN: icon colours are drawn lit, the world adds its own light


def toned(rgb):
    """An icon colour as VoxelShapes draws it in the world (times SEEN in linear, back to sRGB)."""
    out = []
    for ch in rgb:
        x = ch / 255.0 * SEEN
        x = 12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
        out.append(int(round(max(0.0, min(1.0, x)) * 255)))
    return out


def part_entry(g, pivot=(0.0, 0.0, 0.0)):
    return {"v": g.v, "o": [-pivot[0], -pivot[1], -pivot[2]], "c": g.cells()}


def merge_cells(parts):
    """Cells of several (grid, offset) parts in one grid of the first's cell size."""
    g = Grid(parts[0][0].v)
    for pg, off in parts:
        for k, col in pg.c.items():
            p = ((k[0] + 0.5) * pg.v + off[0], (k[1] + 0.5) * pg.v + off[1], (k[2] + 0.5) * pg.v + off[2])
            g.put_pt(p, col)
    return g


def centred(g):
    """g's cells with the model centred in x and z and standing on y 0, as a
    voxel_icons model {"v", "o", "c"}."""
    ks = list(g.c)
    lo = [min(k[i] for k in ks) for i in range(3)]
    hi = [max(k[i] for k in ks) + 1 for i in range(3)]
    o = [-(lo[0] + hi[0]) * 0.5 * g.v, -lo[1] * g.v, -(lo[2] + hi[2]) * 0.5 * g.v]
    return {"v": g.v, "o": o, "c": g.cells()}


def main():
    preview = None
    if "--preview" in sys.argv:
        preview = sys.argv[sys.argv.index("--preview") + 1]
    hub_z = 1.0   # the wheel stands a block out from the bank block's centre
    hub_y = 0.7   # its hub above the bank top when the bank is level with the water (dip 0.5)
    house, wheel = water_house(), water_wheel()
    trestle, buck, sails = wind_trestle(), wind_buck(), wind_sails()
    models = {
        "_about": "Placed models of the waterwheel mill and post windmill (Mills, MillViews), cells in voxel_icons' format {v, o, c: [i, j, k, r, g, b]}, each part about its pivot (the wheel's and sails' hub). Made by tools/items/mill_art.py; regenerate, don't hand-edit.",
        "water.house": part_entry(house),
        "water.wheel": part_entry(wheel),
        "water.shaft": part_entry(water_shaft()),
        "wind.trestle": part_entry(trestle),
        "wind.buck": part_entry(buck),
        "wind.sails": part_entry(sails),
    }
    models["wind.sails"]["hub"] = [0.0, HUB_Y, 1.05]
    with open("assets/models/mill_models.json", "w") as f:
        f.write("{\n")
        keys = list(models)
        for n, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(models[k], separators=(",", ":")), "," if n < len(keys) - 1 else ""))
        f.write("}\n")
    # Ground items and icons: the millstones as they are; each mill as a kit,
    # its wheel or folded sails lying on the millstones beside a few planks.
    stones = millstones()
    kit_planks = Grid(0.03)
    for n in range(3):
        kit_planks.box((-0.45, n * 0.04, -0.12 + n * 0.02), (0.45, n * 0.04 + 0.04, 0.12 + n * 0.02), PLANK)
    small_wheel = Grid(0.03)
    for k, col in wheel.c.items():   # the wheel at a quarter size, lying flat
        p = ((k[0] + 0.5) * V * 0.3, (k[2] + 0.5) * V * 0.3, (k[1] + 0.5) * V * 0.3)
        small_wheel.put_pt(p, col)
    small_sails = Grid(0.03)
    for k, col in sails.c.items():
        p = ((k[0] + 0.5) * V * 0.18, (k[2] + 0.5) * V * 0.18, (k[1] + 0.5) * V * 0.18)
        small_sails.put_pt(p, col)
    kits = {
        "millstones": centred(stones),
        "waterwheel_mill": centred(merge_cells([(stones, (0, 0, 0)), (kit_planks, (0, 0, -0.5)), (small_wheel, (0.15, 0.36, 0.05))])),
        "post_windmill": centred(merge_cells([(stones, (0, 0, 0)), (kit_planks, (0, 0, -0.5)), (kit_planks, (0, 0.12, -0.5)), (small_sails, (0.0, 0.3, 0.0))])),
    }
    ground = {"_about": "Cell models of the mill items lying on the ground, in voxelized.json's format (standing, no lie), merged with it by VoxelItems. Colours are toned as VoxelShapes tones placed pieces (SEEN, then back to sRGB), so the kit on the ground matches the placed mill. Made by tools/items/mill_art.py; regenerate, don't hand-edit."}
    for k, d in kits.items():
        ground[k] = {"v": d["v"], "o": [round(x, 4) for x in d["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in d["c"]], "src": "tools/items/mill_art.py"}
    with open("assets/models/voxel_items_mills.json", "w") as f:
        f.write("{\n")
        keys = list(ground)
        for n, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(ground[k], separators=(",", ":")), "," if n < len(keys) - 1 else ""))
        f.write("}\n")
    for k, d in kits.items():
        voxel_icons.render(d, lay=False).save("assets/textures/items/%s.png" % k)
        print("icon", k, len(d["c"]), "cells")
    if preview:
        os.makedirs(preview, exist_ok=True)
        water = merge_cells([(house, (0, 0, 0)), (wheel, (0, hub_y, hub_z))])
        wind = merge_cells([(trestle, (0, 0, 0)), (buck, (0, 0, 0)), (sails, (0, HUB_Y, 1.05))])
        sheet = Image.new("RGBA", (1600, 860), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        shots = [(water, math.radians(35), "Waterwheel mill (wheel side)"), (water, math.radians(215), "Waterwheel mill (door side)"),
                 (wind, math.radians(30), "Post windmill (sails side)"), (wind, math.radians(200), "Post windmill (tail pole)")]
        for n, (g, yaw, label) in enumerate(shots):
            im = voxel_icons.render(centred(g), size=380, ss=2, yaw=yaw, pitch=math.radians(18), lay=False, margin=0.04)
            sheet.alpha_composite(im, (10 + n * 395, 40))
            dr.text((20 + n * 395, 14), label, fill=(40, 32, 24, 255))
        for n, k in enumerate(kits):
            im = voxel_icons.render(kits[k], size=192, ss=3, lay=False)
            sheet.alpha_composite(im, (40 + n * 260, 470))
            icon = Image.open("assets/textures/items/%s.png" % k).resize((128, 128), Image.NEAREST)
            sheet.alpha_composite(icon, (1020 + n * 180, 520))
            dr.text((50 + n * 260, 450), k + " (on the ground)", fill=(40, 32, 24, 255))
            dr.text((1020 + n * 180, 660), k + " icon", fill=(40, 32, 24, 255))
        sheet.save(os.path.join(preview, "mills_v1.png"))
        print("preview", os.path.join(preview, "mills_v1.png"))


if __name__ == "__main__":
    main()
