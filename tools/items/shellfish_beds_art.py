"""Voxel art for the sea biomes' shellfish (asked for by Kyle, 2026-12-24:
"lets add more shell fish you can eat", "clams", "clusters").

- Voxel models of the beds (plant.<species>_mature_<n>): sea mussel clumps
  on the rock, flat oyster clusters, periwinkles on the low-water rocks,
  whelks on the sand, queen scallops in the seagrass and soft-shell clams'
  siphon holes in the sand, merged into assets/models/voxel_plants.json
  (one entry a line; every other entry kept). Their far sprites come from
  tools/plants/far_sprites.py afterwards.
- Box models of the items lying on the ground, merged into
  assets/models/voxel_items_sea.json (every other entry kept), and their
  64 px icons.

Run from the repository root:
    python3 -I tools/items/shellfish_beds_art.py PREVIEW_DIR   (pictures only)
    python3 -I tools/items/shellfish_beds_art.py --write
    python3 -I tools/plants/far_sprites.py oyster_bed,periwinkles,sea_mussel_bed,scallops,soft_clams,whelks
then `godot --headless --path . --import`.
"""
import json
import math
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "plants"))
import voxel_icons  # noqa: E402
from plants_voxel import Grid  # noqa: E402
from sea_life_art import boxes_to_cells, PLANTS, SEA, ITEMS  # noqa: E402

# Blue mussel (Mytilus edulis): blue-black, a brown edge on young ones.
MUSSEL = [(40, 44, 66), (32, 36, 56), (52, 56, 80)]
MUSSEL_EDGE = [(92, 74, 52), (80, 64, 46)]
BYSSUS = [(120, 100, 64)]
# Native flat oyster (Ostrea edulis): rough grey-brown frilled layers,
# pearly inside.
OYSTER = [(132, 124, 108), (118, 110, 96), (146, 138, 120)]
OYSTER_FRILL = [(170, 160, 138), (158, 148, 128)]
OYSTER_IN = [(232, 230, 222), (220, 222, 216)]
# Common periwinkle (Littorina littorea): dark grey-brown, faint bands.
WINKLE = [(70, 62, 54), (58, 52, 46), (82, 74, 64)]
WINKLE_BAND = [(106, 96, 82)]
# Common whelk (Buccinum undatum): a pale buff spire, ribbed.
WHELK = [(196, 178, 140), (182, 164, 128), (206, 190, 152)]
WHELK_RIB = [(160, 140, 106)]
WHELK_FOOT = [(226, 212, 176)]
# Queen scallop (Aequipecten opercularis): a ribbed fan, red, orange or
# purple-brown.
SCALLOP = [[(176, 78, 62), (160, 66, 52)], [(204, 132, 64), (190, 118, 54)], [(126, 74, 96), (112, 64, 86)]]
SCALLOP_RIB = [(222, 196, 170)]
# Soft-shell clam (Mya arenaria): chalky, dug from the sand.
CLAM = [(220, 214, 196), (206, 200, 182)]
CLAM_SIPHON = [(150, 120, 96)]
MEAT_RAW = [(226, 200, 160), (214, 186, 146)]
MEAT_COOKED = [(222, 150, 84), (208, 136, 74)]
MEAT_BOILED = [(236, 186, 130), (228, 174, 118)]
HOLE = [(92, 82, 62), (80, 72, 54)]
ROCK = [(112, 108, 102), (98, 96, 90), (126, 122, 114)]
WEED = [(106, 88, 36), (96, 78, 30)]
SAND = [(188, 172, 128), (180, 164, 120)]
GRASS = [(62, 96, 52), (52, 84, 44)]


def mussel(g, c, yaw, r, pitch=0.0):
    """A blue mussel: a long pointed wedge, r half-length, tipped up by pitch."""
    v = g.v
    n = max(2, int(r / v))
    fx, fz = math.cos(yaw), math.sin(yaw)
    for t in range(-n, n + 1):
        f = (t + n) / (2.0 * n)
        w = int(round(0.6 + 2.2 * math.sin(math.pi * min(1.0, f * 1.15))))
        lift = math.sin(pitch) * t * v
        for s in range(-w, w + 1):
            px = c[0] + (t * fx - s * fz) * v * math.cos(pitch)
            pz = c[2] + (t * fz + s * fx) * v * math.cos(pitch)
            col = MUSSEL_EDGE if (t == n and abs(s) <= 1) else MUSSEL
            g.put(px, c[1] + lift, pz, g.pick(col))
            if abs(s) < w:
                g.put(px, c[1] + lift + v, pz, g.pick(MUSSEL))


def oyster(g, c, yaw, r, tilt=0.0, open_up=False, meat=None, old=False):
    """A flat oyster: a round, layered, frilled shell, r across."""
    v = g.v
    n = max(2, int(r / v))
    fx, fz = math.cos(yaw), math.sin(yaw)
    for a in range(-n, n + 1):
        for b in range(-n, n + 1):
            d = math.hypot(a, b * 1.15) / n
            if d > 1.0 + 0.12 * math.sin(math.atan2(b, a) * 7.0):
                continue
            px = c[0] + (a * fx - b * fz) * v
            pz = c[2] + (a * fz + b * fx) * v
            y = c[1] + math.sin(tilt) * a * v
            frill = d > 0.75 or int(d * 6) % 2 == 0
            if open_up:
                g.put(px, y, pz, g.pick(OYSTER))
                inner = OYSTER_FRILL if old else OYSTER_IN
                g.put(px, y + v, pz, g.pick(OYSTER_FRILL if d > 0.8 else meat if (meat and d < 0.6) else inner))
            else:
                g.put(px, y, pz, g.pick(OYSTER))
                if d < 0.85:
                    g.put(px, y + v, pz, g.pick(OYSTER_FRILL if frill else OYSTER))


def winkle(g, c, r):
    """A periwinkle: a squat round spiral shell, r across."""
    v = g.v
    n = max(2, int(r / v))
    for a in range(-n, n + 1):
        for b in range(-n, n + 1):
            for y in range(0, n + 2):
                d = math.hypot(a, b) / n
                top = (1.0 - (y / (n + 1.5)) ** 1.4)
                if d <= top:
                    band = (y + int(math.atan2(b, a) * 1.6)) % 3 == 0
                    g.put(c[0] + a * v, c[1] + y * v, c[2] + b * v, g.pick(WINKLE_BAND if band else WINKLE))


def whelk(g, c, yaw, length, foot=False, meat=None):
    """A whelk lying on its side: a tall pointed spire, its opening at the
    wide end, length long."""
    v = g.v
    n = max(3, int(length / v))
    fx, fz = math.cos(yaw), math.sin(yaw)
    for t in range(n + 1):
        f = t / n
        rad = (0.45 * (1.0 - f) + 0.06) * n * 0.5
        k = int(rad)
        for s in range(-k, k + 1):
            for y in range(0, k + 1):
                if s * s + y * y > rad * rad:
                    continue
                px = c[0] + (t * fx - s * fz) * v
                pz = c[2] + (t * fz + s * fx) * v
                rib = (t + y) % 3 == 0
                g.put(px, c[1] + y * v, pz, g.pick(WHELK_RIB if rib else WHELK))
    if foot or meat:
        for s in range(-1, 2):
            g.put(c[0] - fx * v - fz * s * v, c[1], c[2] - fz * v + fx * s * v, g.pick(meat or WHELK_FOOT))
            g.put(c[0] - fx * 2 * v - fz * s * v, c[1], c[2] - fz * 2 * v + fx * s * v, g.pick(meat or WHELK_FOOT))


def scallop(g, c, yaw, r, cols, open_up=False, meat=None):
    """A scallop: a ribbed fan with two ears at the hinge, r across."""
    v = g.v
    n = max(3, int(r / v))
    fx, fz = math.cos(yaw), math.sin(yaw)
    for a in range(-n, n + 1):
        for b in range(0, 2 * n + 1):
            ang = math.atan2(a, b + 0.5)
            d = math.hypot(a, b) / (2.0 * n) * 1.6
            if d > 1.0 or abs(ang) > 0.95:
                ear = b <= 1 and abs(a) <= n * 0.7
                if not ear:
                    continue
            px = c[0] + (a * fx - b * fz) * v
            pz = c[2] + (a * fz + b * fx) * v
            rib = int((ang + 1.0) * 7.0) % 2 == 0
            g.put(px, c[1], pz, g.pick(cols))
            if not open_up and d < 0.85 and b > 1:
                g.put(px, c[1] + v, pz, g.pick(SCALLOP_RIB if rib and d > 0.3 else cols))
            elif open_up and meat and 0.1 < d < 0.7:
                g.put(px, c[1] + v, pz, g.pick(meat))
                if d < 0.4:
                    g.put(px, c[1] + 2 * v, pz, g.pick(meat))


def clam(g, c, yaw, r, meat=None):
    """A soft-shell clam: a chalky oval, gaping at one end for its siphon."""
    v = g.v
    n = max(2, int(r / v))
    fx, fz = math.cos(yaw), math.sin(yaw)
    for a in range(-n, n + 1):
        for b in range(-n, n + 1):
            d = math.hypot(a / 1.0, b * 1.5) / n
            if d > 1.0:
                continue
            px = c[0] + (a * fx - b * fz) * v
            pz = c[2] + (a * fz + b * fx) * v
            top = int(round(n * 0.55 * math.sqrt(max(0.0, 1.0 - d * d))))
            for y in range(0, top + 1):
                g.put(px, c[1] + y * v, pz, g.pick(meat if (meat and y == top and d < 0.6) else CLAM))
    for t in range(n, n + 3):
        g.put(c[0] + fx * t * v, c[1] + v, c[2] + fz * t * v, g.pick(meat or CLAM_SIPHON))


def rock(g, c, r, squash=0.55):
    g.ball(c, r, ROCK, squash=squash)


def hole(g, x, z, big=False):
    v = g.v
    for a in ((0, 0), (1, 0)) if big else ((0, 0),):
        g.put(x + a[0] * v, 0.0, z + a[1] * v, g.pick(HOLE))


# --- the beds ---------------------------------------------------------------

def sea_mussel_bed(stage, var):
    """Blue mussels packed in clumps over a low rock, tied on by their
    threads, a strand of wrack among them."""
    g = Grid(0.006, 4100 + var)
    rock(g, (0.0, 0.0, 0.0), 0.13, 0.35)
    for k in range(70 + var * 15):
        a = g.r.uniform(0, math.tau)
        rr = 0.23 * math.sqrt(g.r.uniform(0.0, 1.0))
        x, z = math.cos(a) * rr, math.sin(a) * rr
        y = 0.045 * max(0.0, 1.0 - (rr / 0.13) ** 2) + g.r.uniform(0.0, 0.02)
        mussel(g, (x, y, z), g.r.uniform(0, math.tau), g.r.uniform(0.024, 0.034), pitch=g.r.uniform(0.3, 1.1))
    for k in range(6):
        a = g.r.uniform(0, math.tau)
        g.put(math.cos(a) * 0.21, 0.0, math.sin(a) * 0.21, g.pick(BYSSUS))
    if var == 2:
        g.line((-0.22, 0.01, 0.1), (0.05, 0.03, 0.2), WEED, w=0.006)
    return g


def oyster_bed(stage, var):
    """Flat oysters grown together into a cluster, young ones on the old,
    on a bed of old shells."""
    g = Grid(0.006, 4200 + var)
    for k in range(10):
        oyster(g, (g.r.uniform(-0.22, 0.22), 0.0, g.r.uniform(-0.22, 0.22)), g.r.uniform(0, math.tau), 0.035, open_up=True, old=True)
    layers = [(0.0, 0.0, 0.0, 0.07), (0.05, 0.02, -0.04, 0.06), (-0.06, 0.03, 0.03, 0.055), (0.0, 0.05, 0.02, 0.05),
              (0.08, 0.01, 0.07, 0.05), (-0.04, 0.07, -0.05, 0.04)]
    for k, (x, y, z, r) in enumerate(layers[: 4 + var]):
        oyster(g, (x, y, z), g.r.uniform(0, math.tau), r, tilt=g.r.uniform(-0.6, 0.6))
    return g


def periwinkles(stage, var):
    """Periwinkles crowded on a wet rock and among the wrack at its foot."""
    g = Grid(0.004, 4300 + var)
    rock(g, (0.04, 0.0, -0.02), 0.09, 0.5)
    g.line((-0.22, 0.0, 0.12), (0.18, 0.0, 0.2), WEED, w=0.008)
    for k in range(14 + var * 4):
        a = g.r.uniform(0, math.tau)
        rr = g.r.uniform(0.0, 0.2)
        x, z = 0.04 + math.cos(a) * rr, -0.02 + math.sin(a) * rr
        y = 0.045 * max(0.0, 1.0 - (rr / 0.09) ** 2) if rr < 0.09 else 0.0
        winkle(g, (x, y, z), g.r.uniform(0.014, 0.02))
    return g


def whelks(stage, var):
    """Two or three whelks out on the sand, one with its foot out."""
    g = Grid(0.005, 4400 + var)
    for k in range(2 + var):
        whelk(g, (g.r.uniform(-0.15, 0.1), 0.0, g.r.uniform(-0.15, 0.15)), g.r.uniform(0, math.tau), g.r.uniform(0.07, 0.1), foot=(k == 0))
    for k in range(5):
        hole(g, g.r.uniform(-0.22, 0.22), g.r.uniform(-0.22, 0.22))
    return g


def scallops(stage, var):
    """Queen scallops lying in a clearing of the seagrass."""
    g = Grid(0.005, 4500 + var)
    for k in range(10):
        a = g.r.uniform(0, math.tau)
        x, z = math.cos(a) * g.r.uniform(0.17, 0.24), math.sin(a) * g.r.uniform(0.17, 0.24)
        for y in range(0, g.r.randint(6, 14)):
            g.put(x, y * g.v, z, g.pick(GRASS))
    for k in range(3 + var):
        scallop(g, (g.r.uniform(-0.12, 0.1), 0.0, g.r.uniform(-0.12, 0.1)), g.r.uniform(0, math.tau), 0.03, SCALLOP[(k + var) % 3])
    return g


def soft_clams(stage, var):
    """Soft-shell clams under the sand: their paired siphon holes, one
    shell half dug out."""
    g = Grid(0.004, 4600 + var)
    for k in range(9 + var * 3):
        x, z = g.r.uniform(-0.22, 0.22), g.r.uniform(-0.22, 0.22)
        hole(g, x, z, big=True)
        hole(g, x, z + g.v, big=True)
    clam(g, (g.r.uniform(-0.1, 0.1), -0.004, g.r.uniform(-0.1, 0.1)), g.r.uniform(0, math.tau), 0.05)
    if var == 2:
        clam(g, (0.12, -0.004, -0.1), 1.2, 0.045)
    return g


# --- shellfish farms (asked for by Kyle, 2026-12-24: "maybe add the ability
# to farm some type of shellfish like muscle farms") -------------------------

WOOD = [(120, 96, 64), (108, 86, 56), (132, 106, 70)]
WOOD_WET = [(84, 70, 52), (74, 62, 46)]


def mussel_pole(stage, var):
    """A stake driven into the low-water sand. Young: wet wood with the
    first specks of mussel spat; mature: clothed in mussel clumps from the
    sand up to the high-water mark."""
    g = Grid(0.006, 4700 + var)
    h = 1.3
    r = 0.045
    n = int(h / g.v)
    k = int(r / g.v)
    for y in range(n):
        for a in range(-k, k + 1):
            for b in range(-k, k + 1):
                if a * a + b * b <= k * k:
                    col = WOOD_WET if y * g.v < 0.9 else WOOD
                    g.put(a * g.v, y * g.v, b * g.v, g.pick(col))
    for a in range(-k + 1, k):
        g.put(a * g.v, n * g.v, 0.0, g.pick(WOOD))   # the cut top
    if stage == "young":
        for i in range(30 + var * 8):
            ang = g.r.uniform(0, math.tau)
            y = g.r.uniform(0.02, 0.85)
            g.put(math.cos(ang) * (r + g.v), y, math.sin(ang) * (r + g.v), g.pick(MUSSEL))
    else:
        top = 0.9 + 0.05 * var
        for i in range(700 + var * 80):
            ang = g.r.uniform(0, math.tau)
            y = top * math.sqrt(g.r.uniform(0.0, 1.0))
            out = r + g.r.uniform(0.005, 0.06) * (1.0 - 0.4 * y / top)
            mussel(g, (math.cos(ang) * out, y, math.sin(ang) * out), ang + g.r.uniform(-0.6, 0.6) + math.pi / 2, g.r.uniform(0.018, 0.028), pitch=g.r.uniform(0.6, 1.3))
    return g


def oyster_cultch(stage, var):
    """Old oyster shells laid on the shallow gravel for young oysters to
    settle on. Young: the shells with pale specks of spat; mature: grown
    into clusters like a wild oyster bed."""
    if stage == "mature":
        return oyster_bed(stage, var)
    g = Grid(0.006, 4800 + var)
    for i in range(16 + var * 3):
        oyster(g, (g.r.uniform(-0.22, 0.22), 0.0, g.r.uniform(-0.22, 0.22)), g.r.uniform(0, math.tau), g.r.uniform(0.03, 0.04), open_up=(i % 2 == 0), old=True)
    for i in range(24):
        g.put(g.r.uniform(-0.2, 0.2), 2 * g.v, g.r.uniform(-0.2, 0.2), g.pick(OYSTER_IN))
    return g


FARMS = {"mussel_pole": mussel_pole, "oyster_cultch": oyster_cultch}


def write_farms():
    with open(PLANTS) as f:
        data = json.load(f)
    for sp, fn in FARMS.items():
        for k in [k for k in data if k.startswith("plant.%s_" % sp)]:
            del data[k]
        for stage in ("young", "mature"):
            for var in (1, 2):
                data["plant.%s_%s_%d" % (sp, stage, var)] = fn(stage, var).entry()
    with open(PLANTS, "w") as f:
        f.write("{\n")
        keys = list(data.keys())
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


def farm_previews(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    tiles = []
    for sp, fn in FARMS.items():
        for stage in ("young", "mature"):
            g = fn(stage, 1)
            n = int(0.25 / g.v)
            for a in range(-n, n):
                for b in range(-n, n):
                    if (g.i(a * g.v), -1, g.i(b * g.v)) not in g.c:
                        g.c[(g.i(a * g.v), -1, g.i(b * g.v))] = SAND[(a // 4 + b // 4) % 2]
            tiles.append(voxel_icons.render(g.entry(), size=480, ss=2, lay=False, pitch=math.radians(30 if sp == "mussel_pole" else 46)))
    s = Image.new("RGBA", (480 * 4, 480), (64, 92, 100, 255))
    for i, im in enumerate(tiles):
        s.alpha_composite(im, (i * 480, 0))
    s.convert("RGB").save(os.path.join(out_dir, "12_shellfish_farms.jpg"), quality=92)


BEDS = {"sea_mussel_bed": sea_mussel_bed, "oyster_bed": oyster_bed, "periwinkles": periwinkles,
        "whelks": whelks, "scallops": scallops, "soft_clams": soft_clams}


def write_plants():
    with open(PLANTS) as f:
        data = json.load(f)
    for sp, fn in BEDS.items():
        for k in [k for k in data if k.startswith("plant.%s_" % sp)]:
            del data[k]
        for var in (1, 2):
            data["plant.%s_mature_%d" % (sp, var)] = fn("mature", var).entry()
    with open(PLANTS, "w") as f:
        f.write("{\n")
        keys = list(data.keys())
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


# --- items ------------------------------------------------------------------

def grid_boxes(g):
    """A Grid's cells as voxel_items' box list, centred on x and z, base at 0."""
    v = g.v
    xs = [k[0] for k in g.c]; zs = [k[2] for k in g.c]; ys = [k[1] for k in g.c]
    ox = (min(xs) + max(xs) + 1) / 2.0; oz = (min(zs) + max(zs) + 1) / 2.0; oy = min(ys)
    out = []
    for (x, y, z), c in sorted(g.c.items()):
        out.append([round((x - ox) * v, 4), round((y - oy) * v, 4), round((z - oz) * v, 4),
                    round((x - ox + 1) * v, 4), round((y - oy + 1) * v, 4), round((z - oz + 1) * v, 4)] + list(c))
    return out


def sea_mussels_item(seed):
    g = Grid(0.003, seed)
    for k, (x, z, a) in enumerate([(-0.02, -0.01, 0.3), (0.02, 0.0, 2.0), (0.0, 0.025, 4.0), (0.03, -0.03, 1.0)]):
        mussel(g, (x, 0.0, z), a, 0.024)
    return grid_boxes(g)


def oysters_item(meat, seed):
    g = Grid(0.003, seed)
    for k, (x, z) in enumerate([(-0.03, -0.01), (0.03, 0.01), (0.0, 0.04)]):
        oyster(g, (x, 0.0, z), g.r.uniform(0, math.tau), 0.03, open_up=bool(meat), meat=meat)
    return grid_boxes(g)


def oyster_shell_item(seed):
    g = Grid(0.003, seed)
    oyster(g, (0.0, 0.0, 0.0), 0.5, 0.038, open_up=True)
    return grid_boxes(g)


def winkles_item(meat, seed):
    g = Grid(0.002, seed)
    for k in range(7):
        x, z = g.r.uniform(-0.035, 0.035), g.r.uniform(-0.035, 0.035)
        winkle(g, (x, 0.0, z), 0.009)
        if meat:
            g.put(x + 0.01, 0.0, z, g.pick(meat))
            g.put(x + 0.012, 0.0, z + 0.002, g.pick(meat))
    return grid_boxes(g)


def whelks_item(meat, seed):
    g = Grid(0.004, seed)
    whelk(g, (-0.05, 0.0, -0.015), 0.2, 0.09, meat=meat)
    whelk(g, (-0.04, 0.0, 0.03), -0.3, 0.08, meat=meat)
    return grid_boxes(g)


def scallops_item(meat, seed):
    g = Grid(0.003, seed)
    for k, (x, z) in enumerate([(-0.035, 0.0), (0.035, 0.0)]):
        scallop(g, (x, 0.0, z - 0.03), 0.0, 0.03, SCALLOP[k], open_up=bool(meat), meat=meat)
    return grid_boxes(g)


def scallop_shell_item(seed):
    g = Grid(0.003, seed)
    scallop(g, (0.0, 0.0, -0.035), 0.0, 0.034, SCALLOP[1])
    return grid_boxes(g)


def clams_item(meat, seed):
    g = Grid(0.003, seed)
    for k, (x, z, a) in enumerate([(-0.03, -0.01, 0.2), (0.025, 0.015, 2.6), (0.0, -0.04, 1.4)]):
        clam(g, (x, 0.0, z), a, 0.028, meat=meat)
    return grid_boxes(g)


def items():
    return {
        "sea_mussels_raw": sea_mussels_item(41),
        "oysters_raw": oysters_item(None, 42),
        "oysters_cooked": oysters_item(MEAT_COOKED, 43),
        "oysters_boiled": oysters_item(MEAT_BOILED, 44),
        "oyster_shell": oyster_shell_item(45),
        "winkles_raw": winkles_item(None, 46),
        "winkles_cooked": winkles_item(MEAT_COOKED, 47),
        "winkles_boiled": winkles_item(MEAT_BOILED, 48),
        "whelks_raw": whelks_item(None, 49),
        "whelks_cooked": whelks_item(MEAT_COOKED, 50),
        "whelks_boiled": whelks_item(MEAT_BOILED, 51),
        "scallops_raw": scallops_item(None, 52),
        "scallops_cooked": scallops_item(MEAT_COOKED, 53),
        "scallops_boiled": scallops_item(MEAT_BOILED, 54),
        "scallop_shell": scallop_shell_item(55),
        "soft_clams_raw": clams_item(None, 56),
        "soft_clams_cooked": clams_item(MEAT_COOKED, 57),
        "soft_clams_boiled": clams_item(MEAT_BOILED, 58),
    }


def write_items():
    it = items()
    with open(SEA) as f:
        data = json.load(f)
    data.update(it)
    with open(SEA, "w") as f:
        f.write("{\n")
        keys = list(data)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    for k, bx in it.items():
        voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(38)).save(ITEMS + k + ".png")
    return it


def previews(out_dir):
    """Big renders for showing the models before they go in."""
    os.makedirs(out_dir, exist_ok=True)
    tiles = []
    for sp, fn in BEDS.items():
        for var in (1, 2):
            g = fn("mature", var)
            n = int(0.25 / g.v)
            for a in range(-n, n):
                for b in range(-n, n):
                    if (g.i(a * g.v), -1, g.i(b * g.v)) not in g.c:
                        g.c[(g.i(a * g.v), -1, g.i(b * g.v))] = SAND[(a // 4 + b // 4) % 2]
            tiles.append(voxel_icons.render(g.entry(), size=400, ss=2, lay=False, pitch=math.radians(46)))
    s = Image.new("RGBA", (400 * 6, 400 * 2), (64, 92, 100, 255))
    for i, im in enumerate(tiles):
        s.alpha_composite(im, ((i // 2) * 400, (i % 2) * 400))
    s.convert("RGB").save(os.path.join(out_dir, "10_shellfish_beds.jpg"), quality=92)
    it = items()
    tiles = [voxel_icons.render(boxes_to_cells(bx), size=200, ss=2, lay=False, pitch=math.radians(38)) for bx in it.values()]
    s = Image.new("RGBA", (200 * 6, 200 * 3), (70, 74, 90, 255))
    for i, im in enumerate(tiles):
        s.alpha_composite(im, ((i % 6) * 200, (i // 6) * 200))
    s.convert("RGB").save(os.path.join(out_dir, "11_shellfish_items.jpg"), quality=92)


def main():
    if len(sys.argv) > 2 and sys.argv[1] == "--farm-previews":
        farm_previews(sys.argv[2])
        return
    if len(sys.argv) > 1 and sys.argv[1] == "--write-farms":
        write_farms()
        print("shellfish farm art written")
        return
    if len(sys.argv) > 1 and sys.argv[1] != "--write":
        previews(sys.argv[1])
        print("previews written to", sys.argv[1])
        return
    write_plants()
    write_items()
    print("shellfish bed art written")


if __name__ == "__main__":
    main()
