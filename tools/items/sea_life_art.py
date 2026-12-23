"""Voxel art for the sea life (asked for by Kyle, 2026-12-23: sea fish, crabs
and lobsters, edible seaweed, and plants that aren't food).

- Coats (assets/textures/entities/surface_coat_<species>.png) for the cod,
  herring, flounder, edible crab and lobster: the perch's 4-pixel-cell coat
  with its shading kept and its colours moved to the new animal's ramp,
  with speckles for the cod and flounder.
- Voxel models of the sea plants and the shore crab patch, two looks each
  (plant.<species>_mature_<n>), merged into assets/models/voxel_plants.json
  (one entry a line; every other entry kept as it is). Their far sprites
  come from tools/plants/far_sprites.py afterwards.
- Box models of the sea items lying on the ground (assets/models/
  voxel_items_sea.json, merged over voxel_items.json by VoxelItems), and
  their 64 px icons (assets/textures/items/<id>.png) rendered from them with
  tools/items/voxel_icons.py, in the look of the other voxel icons.

Run from the repository root:
    python3 -I tools/items/sea_life_art.py [SHEET.png]
    python3 -I tools/plants/far_sprites.py bladderwrack,dulse,eelgrass,kelp,sea_lettuce,shore_crabs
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
sys.path.insert(0, os.path.join(HERE, "..", "plants"))
import voxel_icons  # noqa: E402
from plants_voxel import Grid, dirv  # noqa: E402

ENT = "assets/textures/entities/"
ITEMS = "assets/textures/items/"
PLANTS = "assets/models/voxel_plants.json"
SEA = "assets/models/voxel_items_sea.json"

# --- coats ----------------------------------------------------------------------

COATS = {
    # dark, mid, light; speckle colour and share
    "cod": ([(70, 64, 40), (132, 122, 82), (190, 180, 130)], (60, 52, 32), 0.18),
    "herring": ([(110, 126, 134), (176, 188, 194), (228, 234, 236)], None, 0.0),
    "flounder": ([(70, 58, 40), (126, 110, 80), (170, 152, 112)], (66, 54, 36), 0.22),
    "edible_crab": ([(110, 56, 30), (168, 98, 58), (204, 136, 86)], None, 0.0),
    "lobster": ([(18, 24, 44), (36, 48, 82), (62, 78, 118)], (14, 18, 30), 0.12),
}


def _lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def _ramp(pal, t):
    t = max(0.0, min(1.0, t))
    a, b, k = (pal[0], pal[1], t / 0.5) if t < 0.5 else (pal[1], pal[2], (t - 0.5) / 0.5)
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def coat(sp):
    pal, speck, share = COATS[sp]
    im = Image.open(ENT + "surface_coat_perch.png").convert("RGBA")
    px = im.load()
    lums = [_lum(px[x, y]) for y in range(im.height) for x in range(im.width)]
    lo, hi = min(lums), max(lums)
    rnd = random.Random(sp)
    for cy in range(0, im.height, 4):
        for cx in range(0, im.width, 4):
            dot = speck is not None and rnd.random() < share
            for y in range(cy, cy + 4):
                for x in range(cx, cx + 4):
                    c = px[x, y]
                    col = speck if dot else _ramp(pal, (_lum(c) - lo) / max(1.0, hi - lo))
                    px[x, y] = col + (255,)
    im.save(ENT + "surface_coat_%s.png" % sp)


# --- sea plants -----------------------------------------------------------------

KELP = [(104, 82, 34), (92, 72, 28), (116, 92, 40), (84, 66, 26)]
KELP_STIPE = [(76, 60, 26), (68, 54, 22)]
DULSE = [(128, 34, 50), (112, 28, 44), (142, 44, 60), (100, 24, 40)]
LETTUCE = [(104, 182, 76), (92, 168, 66), (120, 196, 88), (84, 156, 60)]
EELGRASS = [(58, 104, 50), (50, 94, 44), (68, 116, 58), (46, 86, 40)]
WRACK = [(106, 88, 36), (96, 78, 30), (118, 98, 42), (88, 72, 28)]
BLADDER = [(132, 110, 46), (124, 104, 42)]
STONE = [(118, 114, 106), (104, 100, 94), (132, 128, 120)]
SHORE_CRAB = [(86, 98, 48), (76, 88, 42), (98, 106, 56)]
CRAB_BELLY = [(196, 170, 120)]
EYE = (20, 18, 14)


KELP_OLD = [(86, 72, 34), (76, 64, 30), (96, 80, 40)]
KELP_NEW = [(132, 112, 48), (120, 102, 42)]
EEL_DEAD = [(120, 112, 70), (108, 100, 62), (96, 92, 56)]
EEL_FLOWER = [(196, 196, 150), (180, 184, 136)]
DULSE_PALE = [(150, 66, 76), (136, 56, 66)]
WRACK_TIP = [(186, 164, 70), (170, 150, 62), (198, 176, 82)]


def kelp(stage, var):
    """Young: one short strap. Grown: a tall stipe from a holdfast with two
    long blades streaming in the swell. Winter (dormant): the old blade worn
    to tatters, a pale new blade starting at its foot, as real kelp does."""
    g = Grid(0.04, 1500 + var)
    for a in range(6):
        aa = a * math.tau / 6 + g.r.uniform(-0.3, 0.3)
        g.line((0, 0, 0), (math.cos(aa) * 0.1, 0.02, math.sin(aa) * 0.1), KELP_STIPE)
    lean = g.r.uniform(0, math.tau)
    n = 1 if stage == "young" else 2 + var % 2
    for k in range(n):
        h = g.r.uniform(1.6, 2.4) * (0.4 if stage == "young" else 1.0)
        a = lean + g.r.uniform(-0.5, 0.5)
        base = (g.r.uniform(-0.04, 0.04), 0.03, g.r.uniform(-0.04, 0.04))
        top = g.curve(base, dirv(a, math.radians(80)), h * 0.3, 0.0, KELP_STIPE)
        if stage == "dormant":
            g.blade(top, dirv(a, math.radians(70)), 0.3, 0.2, 0.0, KELP_NEW, shape="lance")
            mid = (top[0] + math.cos(a) * 0.3, top[1] + 0.3, top[2] + math.sin(a) * 0.3)
            for t in range(4):
                g.blade((mid[0], mid[1] + t * 0.12, mid[2]), dirv(a + g.r.uniform(-0.6, 0.6), math.radians(60)), 0.18, 0.08, 0.04, KELP_OLD, shape="strap")
            continue
        for turn in (0.0, 1.4):
            g.blade(top, dirv(a + turn, math.radians(74)), h * 0.72, 0.26 * (0.7 if stage == "young" else 1.0), -0.12, KELP, shape="strap")
    return g


def dulse(stage, var):
    """A tuft of flat red fronds, forked at the tips, on a gravel stone:
    small when young, worn short and paler in winter."""
    g = Grid(0.02, 1600 + var)
    g.ball((0, 0.02, 0), 0.04, STONE, squash=0.6)
    n = (3 if stage == "young" else 6) + var
    size = {"young": 0.55, "dormant": 0.6}.get(stage, 1.0)
    cols = DULSE_PALE if stage == "dormant" else DULSE
    for a in [i * math.tau / n + g.r.uniform(-0.3, 0.3) for i in range(n)]:
        p = (math.cos(a) * 0.02, 0.04, math.sin(a) * 0.02)
        d = dirv(a, math.radians(g.r.uniform(45, 70)))
        tip = (p[0] + d[0] * 0.14 * size, p[1] + d[1] * 0.14 * size, p[2] + d[2] * 0.14 * size)
        g.blade(p, d, 0.16 * size, 0.06, 0.02, cols, shape="oval")
        if stage != "dormant":
            for sd in (-0.4, 0.4):
                g.blade(tip, dirv(a + sd, math.radians(55)), 0.09 * size, 0.04, 0.02, cols, shape="oval")
    return g


def sea_lettuce(stage, var):
    """Low bright-green sheets, thin and ruffled, lying over each other: one
    small sheet when young, a few scraps in winter."""
    g = Grid(0.02, 1700 + var)
    n = {"young": 1, "dormant": 2}.get(stage, 4 + var)
    k_size = {"young": 0.6, "dormant": 0.5}.get(stage, 1.0)
    for k in range(n):
        a = g.r.uniform(0, math.tau)
        r0 = g.r.uniform(0.0, 0.06)
        c = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        rad = g.r.uniform(0.07, 0.11) * k_size
        m = int(rad / g.v) + 1
        for i in range(-m, m + 1):
            for j in range(-m, m + 1):
                d = math.hypot(i, j) * g.v
                if d > rad * (0.8 + 0.2 * math.sin(math.atan2(j, i) * 5 + k)):
                    continue
                y = 0.01 + 0.06 * (d / rad) ** 2 * (0.5 + 0.5 * math.sin(math.atan2(j, i) * 4 + k * 1.3)) + k * 0.012
                g.put(c[0] + i * g.v, y, c[2] + j * g.v, g.pick(LETTUCE))
    return g


def eelgrass(stage, var):
    """A dense tuft of long thin green ribbons bending over in the water;
    young: a few short shoots; flowering (summer): pale seed spikes among the
    leaves; dormant (winter): a few short leaves left, the rest worn brown."""
    g = Grid(0.02, 1800 + var)
    lean = g.r.uniform(0, math.tau)
    n = {"young": 6, "dormant": 7}.get(stage, 14 + 3 * var)
    hk = {"young": 0.45, "dormant": 0.4}.get(stage, 1.0)
    for k in range(n):
        a = g.r.uniform(0, math.tau)
        r0 = g.r.uniform(0.0, 0.12)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = g.r.uniform(0.5, 0.85) * hk
        cols = EEL_DEAD if stage == "dormant" and k % 2 == 0 else EELGRASS
        tip = g.curve(base, dirv(lean + g.r.uniform(-0.6, 0.6), math.radians(g.r.uniform(62, 80))), h, h * 0.18, cols)
        if stage == "flowering" and k % 4 == 0:
            g.line((base[0], h * 0.45, base[2]), (base[0] + 0.03, h * 0.62, base[2]), EEL_FLOWER, w=0.03)
    return g


def bladderwrack(stage, var):
    """A clump of olive-brown fronds forking again and again, with paired air
    bladders, over a stone at the sea's edge; young: one short frond;
    flowering (spring and early summer): swollen yellow-olive fruiting tips."""
    g = Grid(0.02, 1900 + var)
    g.ball((0, 0.04, 0), 0.07, STONE, squash=0.55)
    depth0 = 1 if stage == "young" else 2

    def frond(p, a, pitch, length, depth):
        d = dirv(a, math.radians(pitch))
        tip = (p[0] + d[0] * length, p[1] + d[1] * length, p[2] + d[2] * length)
        g.line(p, tip, WRACK)
        mid = tuple((p[q] + tip[q]) * 0.5 for q in range(3))
        side = (-d[2], 0, d[0])
        for sd in (-1, 1):
            g.put(mid[0] + side[0] * 0.02 * sd, mid[1], mid[2] + side[2] * 0.02 * sd, g.pick(BLADDER))
        if depth > 0:
            for sd in (-0.5, 0.5):
                frond(tip, a + sd * 1.1, pitch - 6, length * 0.8, depth - 1)
        elif stage == "flowering":
            g.ball(tip, 0.022, WRACK_TIP)

    n = 1 if stage == "young" else 3 + var
    for a in [i * math.tau / n + g.r.uniform(-0.3, 0.3) for i in range(n)]:
        frond((math.cos(a) * 0.03, 0.06, math.sin(a) * 0.03), a, 68, 0.11, depth0)
    return g


SHORE_CRAB_LIGHT = [(96, 110, 58), (88, 100, 52)]


def _little_crab(g, c, yaw, size, shell=None, light=None, belly=None):
    """A shore crab (Carcinus): a broad green-brown shell, wider at the front
    with three teeth each side of the eyes, four jointed legs a side bent
    down to the ground, and two claws held in front."""
    SHORE_CRAB = shell or globals()["SHORE_CRAB"]
    SHORE_CRAB_LIGHT = light or globals()["SHORE_CRAB_LIGHT"]
    CRAB_BELLY = belly or globals()["CRAB_BELLY"]
    fx, fz = math.cos(yaw), math.sin(yaw)       # forward
    sx, sz = -fz, fx                            # side
    v = g.v

    def at(f, s, y):
        return (c[0] + fx * f * v * size + sx * s * v * size, c[1] + y * v * size, c[2] + fz * f * v * size + sz * s * v * size)

    # the shell: a rounded trapezoid, domed
    for f in range(-3, 4):
        half = 4 if f >= 0 else 4 - (abs(f) + 1) // 2
        for s in range(-half, half + 1):
            g.put(*at(f, s, 1), g.pick(SHORE_CRAB))
            if abs(s) < half - 1 and -2 < f < 3:
                g.put(*at(f, s, 2), g.pick(SHORE_CRAB_LIGHT if (f + s) % 3 == 0 else SHORE_CRAB))
    for s in range(-3, 4):
        g.put(*at(-1, s, 0), CRAB_BELLY[0])
    for sd in (-1, 1):
        for t in range(3):
            g.put(*at(3 - t, sd * (4 + (1 if t == 1 else 0)), 1), SHORE_CRAB[0])   # the teeth on the front edge
        g.put(*at(4, sd * 1, 2), EYE)
        # four legs a side: out and up to the knee, then down to the ground
        for k in range(4):
            f0 = 1.5 - k * 1.3
            fa = f0 - k * 0.6
            g.line(at(f0, sd * 3.5, 1), at(fa, sd * 6.5, 2.5), SHORE_CRAB)
            g.line(at(fa, sd * 6.5, 2.5), at(fa - 0.5, sd * 8.0, 0), SHORE_CRAB)
        # a claw: arm forward and in, then a heavy hand with paler fingers
        g.line(at(3, sd * 3, 1), at(5, sd * 4.5, 1.5), SHORE_CRAB)
        for f in (5, 6, 7):
            for w in (4, 5):
                g.put(*at(f, sd * w, 1.5), g.pick(SHORE_CRAB))
                g.put(*at(f, sd * w, 2.5), g.pick(SHORE_CRAB))
        g.put(*at(8, sd * 4, 1.5), CRAB_BELLY[0])
        g.put(*at(8, sd * 4, 2.5), EYE)


def shore_crabs(stage, var):
    """Two or three shore crabs among stones and a strand of wrack."""
    g = Grid(0.008, 2000 + var)
    for p in [(-0.16, 0.1), (0.15, -0.12), (0.02, 0.17)][: 2 + var % 2]:
        g.ball((p[0], 0.015, p[1]), 0.035, STONE, squash=0.5)
    g.line((-0.2, 0.0, -0.18), (-0.05, 0.0, -0.2), WRACK, w=0.008)
    for k, p in enumerate([(0.0, 0.0), (-0.15, -0.1), (0.14, 0.1)][: 1 + var]):
        _little_crab(g, (p[0], 0.0, p[1]), g.r.uniform(0, math.tau), 1.0)
    return g


# Each species' growth stages (data/plants.json "stages"), as the models are drawn.
SEA_PLANTS = {"kelp": (kelp, ["young", "mature", "dormant"]), "dulse": (dulse, ["young", "mature", "dormant"]),
              "sea_lettuce": (sea_lettuce, ["young", "mature", "dormant"]),
              "eelgrass": (eelgrass, ["young", "mature", "flowering", "dormant"]),
              "bladderwrack": (bladderwrack, ["young", "mature", "flowering"]), "shore_crabs": (shore_crabs, ["mature"])}


def write_plants():
    with open(PLANTS) as f:
        data = json.load(f)
    for sp, (fn, stages) in SEA_PLANTS.items():
        for k in [k for k in data if k.startswith("plant.%s_" % sp)]:
            del data[k]
        for st in stages:
            for var in (1, 2):
                data["plant.%s_%s_%d" % (sp, st, var)] = fn(st, var).entry()
    with open(PLANTS, "w") as f:
        f.write("{\n")
        keys = list(data.keys())
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


# --- items ----------------------------------------------------------------------

class Vox:
    """Cells of size v (metres) on a grid; boxes() gives voxel_items' box list
    centred on x and z with its base at y = 0."""

    def __init__(self, v, seed):
        self.v = v
        self.c = {}
        self.r = random.Random(seed)

    def put(self, x, y, z, col):
        self.c[(x, y, z)] = col if not isinstance(col, list) else self.r.choice(col)

    def boxes(self):
        xs = [k[0] for k in self.c]; zs = [k[2] for k in self.c]; ys = [k[1] for k in self.c]
        ox = (min(xs) + max(xs) + 1) / 2.0
        oz = (min(zs) + max(zs) + 1) / 2.0
        oy = min(ys)
        v = self.v
        out = []
        for (x, y, z), c in sorted(self.c.items()):
            out.append([round((x - ox) * v, 4), round((y - oy) * v, 4), round((z - oz) * v, 4),
                        round((x - ox + 1) * v, 4), round((y - oy + 1) * v, 4), round((z - oz + 1) * v, 4)] + list(c))
        return out


CRAB_RAW = [(132, 76, 48), (118, 66, 42), (146, 88, 56)]
CRAB_COOKED = [(206, 92, 44), (188, 80, 38), (222, 108, 54)]
CRAB_BOILED = [(222, 104, 52), (210, 94, 46), (236, 122, 66)]
LOB_RAW = [(36, 48, 82), (28, 38, 66), (46, 58, 96)]
LOB_COOKED = [(196, 64, 32), (178, 54, 28), (214, 80, 40)]
LOB_BOILED = [(214, 74, 36), (200, 64, 30), (230, 92, 46)]
DULSE_DRY = [(84, 22, 34), (72, 18, 30), (96, 28, 40)]
KELP_DRY = [(60, 50, 22), (52, 44, 20), (70, 58, 26)]
BAND = [(150, 130, 90)]


def crab_item(cols, belly):
    """The item: one crab, drawn as the shore crab patch draws them."""
    g = Grid(0.008, 1)
    _little_crab(g, (0.0, 0.0, 0.0), math.pi * 0.5, 1.0, shell=cols, light=[tuple(min(255, int(ch * 1.15)) for ch in cols[0])], belly=belly)
    v = g.v
    xs = [k[0] for k in g.c]; zs = [k[2] for k in g.c]; ys = [k[1] for k in g.c]
    ox = (min(xs) + max(xs) + 1) / 2.0; oz = (min(zs) + max(zs) + 1) / 2.0; oy = min(ys)
    out = []
    for (x, y, z), c in sorted(g.c.items()):
        out.append([round((x - ox) * v, 4), round((y - oy) * v, 4), round((z - oz) * v, 4),
                    round((x - ox + 1) * v, 4), round((y - oy + 1) * v, 4), round((z - oz + 1) * v, 4)] + list(c))
    return out


def lobster_item(cols, red):
    m = Vox(0.01, 2)
    for z in range(-12, 9):
        w = 2 if z > -2 else (2 if z > -8 else 1)
        for x in range(-w, w + 1):
            m.put(x, 0, z, cols)
            if abs(x) < w and z > -10:
                m.put(x, 1, z, cols)
    for x in range(-3, 4):
        m.put(x, 0, -13, cols)
    for s in (-1, 1):
        for k in range(6):
            m.put(s * (2 + k // 3), 0, 9 + k, cols)
        for x in range(3, 7):
            for z in range(13, 20):
                if (x == 6 and z in (13, 19)) or (z == 19 and x == 3):
                    continue
                m.put(s * x, 0, z, cols)
                if 3 < x < 6 and 13 < z < 19:
                    m.put(s * x, 1, z, cols)
        m.put(s * 1, 0, 9, red[0])
        for k in range(10):
            m.put(s * (1 + k // 4), 0, 10 + k, red[0])
        m.put(s * 1, 2, 7, EYE)
        for k in range(4):
            m.put(s * 3, 0, 4 - 3 * k, red[0])
    return m.boxes()


def frond_pile(cols, seed, n=5, length=10, width=3, h=3):
    m = Vox(0.01, seed)
    for k in range(n):
        a = m.r.uniform(0, math.pi)
        cx, cz = m.r.uniform(-3, 3), m.r.uniform(-3, 3)
        y = m.r.randrange(0, h)
        for t in range(length):
            for w in range(-width // 2, width // 2 + 1):
                x = int(round(cx + math.cos(a) * (t - length / 2) - math.sin(a) * w))
                z = int(round(cz + math.sin(a) * (t - length / 2) + math.cos(a) * w))
                m.put(x, y, z, cols)
    return m.boxes()


def ribbons_bundle(cols, seed, band=None, n=9, length=26, ruffle=False):
    m = Vox(0.01, seed)
    for k in range(n):
        x0 = (k % 3) - 1
        y0 = k // 3
        for z in range(length):
            dx = int(round(math.sin(z * 0.35 + k) * (1.5 if ruffle else 0.6)))
            m.put(x0 * 2 + dx, y0, z - length // 2, cols)
    if band:
        for x in range(-3, 4):
            for y in range(0, 4):
                m.put(x, y, 0, band)
    return m.boxes()


def sheet(cols, seed):
    m = Vox(0.01, seed)
    for k in range(3):
        cx, cz = m.r.uniform(-3, 3), m.r.uniform(-3, 3)
        for x in range(-8, 9):
            for z in range(-8, 9):
                d = math.hypot(x, z)
                if d > 7 + 1.5 * math.sin(math.atan2(z, x) * 5 + k):
                    continue
                y = k + (1 if d > 5 and math.sin(math.atan2(z, x) * 4 + k) > 0.3 else 0)
                m.put(int(cx + x), y, int(cz + z), cols)
    return m.boxes()


def wrack_pile(seed):
    m = Vox(0.01, seed)
    for k in range(4):
        a = m.r.uniform(0, math.tau)

        def branch(x, z, a, length, depth, y):
            for t in range(length):
                xx = int(round(x + math.cos(a) * t)); zz = int(round(z + math.sin(a) * t))
                m.put(xx, y, zz, WRACK)
                m.put(xx + int(round(-math.sin(a))), y, zz + int(round(math.cos(a))), WRACK)
                if t == length // 2:
                    m.put(xx + int(round(-math.sin(a) * 2)), y + 1, zz + int(round(math.cos(a) * 2)), BLADDER)
                    m.put(xx - int(round(-math.sin(a) * 1)), y + 1, zz - int(round(math.cos(a) * 1)), BLADDER)
            if depth > 0:
                ex = x + math.cos(a) * length; ez = z + math.sin(a) * length
                branch(ex, ez, a + 0.5, int(length * 0.7), depth - 1, y)
                branch(ex, ez, a - 0.5, int(length * 0.7), depth - 1, y)
        branch(0, 0, a, 6, 2, k % 2)
    return m.boxes()


def items():
    return {
        "crab_raw": crab_item(CRAB_RAW, CRAB_BELLY),
        "crab_cooked": crab_item(CRAB_COOKED, [(232, 170, 110)]),
        "crab_boiled": crab_item(CRAB_BOILED, [(240, 184, 124)]),
        "lobster_raw": lobster_item(LOB_RAW, [(150, 64, 30)]),
        "lobster_cooked": lobster_item(LOB_COOKED, [(232, 120, 70)]),
        "lobster_boiled": lobster_item(LOB_BOILED, [(240, 136, 84)]),
        "dulse": frond_pile(DULSE, 11),
        "dulse_dried": frond_pile(DULSE_DRY, 12, n=6, length=8, width=2, h=2),
        "sea_lettuce": sheet(LETTUCE, 13),
        "kelp": ribbons_bundle(KELP, 14, n=6, length=30, ruffle=True),
        "kelp_dried": frond_pile(KELP_DRY, 15, n=5, length=12, width=3, h=3),
        "eelgrass": ribbons_bundle(EELGRASS, 16, band=BAND),
        "bladderwrack": wrack_pile(17),
    }


def boxes_to_cells(boxes):
    v = round(boxes[0][3] - boxes[0][0], 4)
    xs = [b[0] for b in boxes]; zs = [b[2] for b in boxes]
    mx, mz = min(xs), min(zs)
    c = [[round((b[0] - mx) / v), round(b[1] / v), round((b[2] - mz) / v)] + list(b[6:9]) for b in boxes]
    return {"v": v, "o": [0.0, 0.0, 0.0], "c": c}


def write_items(sheet_path=None):
    it = items()
    more = {"_about": "Box models of the sea life items lying on the ground (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/sea_life_art.py; regenerate, don't hand-edit."}
    more.update(it)
    with open(SEA, "w") as f:
        f.write("{\n")
        keys = list(more)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(more[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    icons = []
    for k, bx in it.items():
        img = voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(38))
        img.save(ITEMS + k + ".png")
        icons.append(img)
    if sheet_path:
        s = Image.new("RGBA", (64 * 4 * len(icons), 256), (70, 74, 90, 255))
        for i, im in enumerate(icons):
            s.alpha_composite(im.resize((256, 256), Image.NEAREST), (i * 256, 0))
        s.convert("RGB").save(sheet_path)


def main():
    for sp in COATS:
        coat(sp)
    write_plants()
    write_items(sys.argv[1] if len(sys.argv) > 1 else None)
    print("sea life art written")


if __name__ == "__main__":
    main()
