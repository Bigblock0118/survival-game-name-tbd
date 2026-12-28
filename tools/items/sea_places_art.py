"""Art for the fishing banks, boulder reefs and lagoons (asked for by Kyle,
2026-12-28: "big rocks covered in anemones, sponges and sea fans", "young fish
and swans").

- Voxel models of what grows on a boulder reef (plant.<species>_mature_<n>):
  snakelocks anemones, sea sponges (yellow branching and orange crusts) and
  pink sea fans, each with a lighter copy for further off (`_lod1`), merged into assets/models/voxel_plants.json (one entry a
  line; every other entry kept). Their far sprites come from
  tools/plants/far_sprites.py afterwards.
- Box models of the items lying on the ground, merged into
  assets/models/voxel_items_sea.json (every other entry kept), and their
  64 px icons.
- Coats (assets/textures/entities/surface_coat_<species>.png): the mute swan's
  white, from the mallard's coat, and the young mullet's grey, from the
  herring's.

Run from the repository root:
    python3 -I tools/items/sea_places_art.py PREVIEW_DIR   (pictures only)
    python3 -I tools/items/sea_places_art.py --write
    python3 -I tools/plants/far_sprites.py anemones,sea_fans,sea_sponges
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
from plants_voxel import Grid  # noqa: E402
from sea_life_art import boxes_to_cells, PLANTS, SEA, ITEMS, _lum, _ramp  # noqa: E402
from shellfish_beds_art import grid_boxes  # noqa: E402

ENT = "assets/textures/entities/"

# Snakelocks anemone (Anemonia viridis): a grey-brown column under a crown of
# long green tentacles with purple tips.
COLUMN = [(132, 112, 84), (120, 100, 74), (144, 124, 94)]
TENTACLE = [(110, 148, 78), (98, 136, 70), (124, 160, 88)]
TIP = [(166, 84, 150), (150, 72, 138)]
COOKED = [(176, 126, 62), (158, 108, 50), (192, 144, 78)]
COOKED_EDGE = [(120, 78, 38)]
# Yellow branching sponge (Axinella) and an orange crust.
SPONGE = [(222, 176, 62), (208, 160, 50), (234, 190, 78)]
SPONGE_PORE = [(150, 108, 34)]
CRUST = [(206, 104, 48), (192, 92, 40), (218, 118, 60)]
# Pink sea fan (Eunicella verrucosa).
FAN = [(222, 142, 140), (208, 126, 126), (234, 160, 154)]
FAN_STEM = [(176, 96, 98), (164, 86, 90)]
# The crust every stand grows on: pink coralline weed, orange sponge, olive turf.
CORAL = [(186, 112, 124), (172, 98, 112), (198, 126, 136)]
TURF = [(104, 112, 62), (92, 100, 54), (118, 124, 72)]

COATS = {
    "mute_swan": ("duck", [(226, 226, 222), (242, 242, 239), (252, 252, 250)]),
    "young_mullet": ("herring", [(104, 116, 118), (156, 168, 168), (208, 214, 210)]),
}


def anemone(g, c, r, cooked=False):
    """One anemone, its crown r across, the tentacles curling out and down."""
    v = g.v
    n = max(1, int(r * 0.4 / v))
    high = r * 0.6
    for y in range(int(high / v) + 1):
        for a in range(-n, n + 1):
            for b in range(-n, n + 1):
                if a * a + b * b <= n * n + 0.5:
                    g.put(c[0] + a * v, c[1] + y * v, c[2] + b * v, g.pick(COOKED if cooked else COLUMN))
    arms = 13 if v < 0.02 else 9
    for ring, reach in ((0, 1.0), (1, 0.62)):
        for k in range(arms - ring * 4):
            ang = math.tau * k / (arms - ring * 4) + g.r.uniform(-0.15, 0.15) + ring * 0.3
            up = g.r.uniform(0.5, 0.9) if ring == 0 else g.r.uniform(1.4, 2.0)
            m = math.hypot(1.0, up)
            d = (math.cos(ang) / m, up / m, math.sin(ang) / m)
            ln = r * reach * g.r.uniform(1.0, 1.3)
            body, tip = (COOKED, COOKED_EDGE) if cooked else (TENTACLE, TIP)
            g.curve((c[0], c[1] + high, c[2]), d, ln, ln * (0.55 if ring == 0 else 0.1),
                    lambda t, b=body, p=tip: g.pick(p if t > 0.9 else b), w=v)


REEF_CELL = 0.03   # coarse, since a reef draws hundreds of stands at once


def mat(g, r, main, second, seed):
    """A ragged crust about r in radius and two cells thick, mostly `main`
    with blotches of `second` and gaps where the rock shows."""
    rnd = random.Random(seed)
    waves = [(rnd.uniform(0, math.tau), rnd.uniform(9, 17), rnd.uniform(0, math.tau)) for _ in range(5)]
    n = int(r * 1.25 / g.v)
    for a in range(-n, n + 1):
        for b in range(-n, n + 1):
            x, z = a * g.v, b * g.v
            f = sum(math.sin((x * math.cos(d) + z * math.sin(d)) * k + o) for d, k, o in waves) / 2.6
            edge = math.hypot(x, z) / r + 0.22 * f
            if edge > 1.0:
                continue
            blotch = sum(math.sin((x * math.cos(d + 1) + z * math.sin(d + 1)) * k * 1.5 + o) for d, k, o in waves) / 2.6
            if blotch < -0.75:
                continue
            cols = second if blotch > 0.45 else main
            high = 2 if edge < 0.82 and f > -0.3 else 1
            shade = cols[int((f + 2) * 4) % 3]
            for y in range(high):
                g.c[(a, y, b)] = shade


def spread(g, n, r, apart):
    """n spots within r, at least `apart` from each other."""
    spots = []
    for _ in range(900):
        if len(spots) >= n:
            break
        a, d = g.r.uniform(0, math.tau), r * math.sqrt(g.r.random())
        q = (math.cos(a) * d, math.sin(a) * d)
        if all(math.dist(q, o) >= apart for o in spots):
            spots.append(q)
    return spots


def anemones(stage, var):
    """A crowd of snakelocks anemones on a crust of pink coralline weed."""
    g = Grid(REEF_CELL, 5100 + var)
    mat(g, 0.46, CORAL, TURF, 5110 + var)
    for x, z in spread(g, 7 + var, 0.36, 0.22):
        anemone(g, (x, 0.02, z), g.r.uniform(0.11, 0.16))
    return g


def branch(g, p, d, ln, depth, cols, w):
    """A finger of sponge that forks as it rises."""
    q = tuple(p[i] + d[i] * ln for i in range(3))
    g.line(p, q, cols, w)
    if depth <= 0:
        return
    for s in (-1, 1):
        a = g.r.uniform(0.45, 0.85) * s
        b = g.r.uniform(-0.6, 0.6)
        e = (d[0] + a, d[1] * 0.8 + 0.35, d[2] + b)
        m = math.sqrt(sum(i * i for i in e))
        branch(g, q, tuple(i / m for i in e), ln * g.r.uniform(0.7, 0.9), depth - 1, cols, w)


def sea_sponges(stage, var):
    """Yellow branching sponges standing up from orange crusts."""
    g = Grid(REEF_CELL, 5200 + var)
    mat(g, 0.44, CRUST, CORAL, 5210 + var)
    for x, z in spread(g, 5, 0.34, 0.2):
        g.ball((x, 0.02, z), g.r.uniform(0.05, 0.085), CRUST, squash=0.55)
    cols = SPONGE * 6 + SPONGE_PORE
    crust = set(g.c)
    for x, z in spread(g, 3 + var, 0.26, 0.2):
        branch(g, (x, 0.03, z), (0.0, 1.0, 0.0), g.r.uniform(0.09, 0.12), 3, cols, 0.05)
    for k in sorted(set(g.c) - crust):
        g.c[k] = g.pick(cols)   # speckled cell by cell, not in bands
    return g


def sea_fans(stage, var):
    """Pink sea fans: flat, finely forked fans held across the current."""
    g = Grid(REEF_CELL, 5300 + var)
    mat(g, 0.4, TURF, CORAL, 5310 + var)
    base = 0.35 * (-1) ** var

    def fork(at, turn, x, y, ang, ln, depth):
        nx, ny = x + math.sin(ang) * ln, y + math.cos(ang) * ln
        g.line((at[0] + x * math.cos(turn), y, at[1] + x * math.sin(turn)), (at[0] + nx * math.cos(turn), ny, at[1] + nx * math.sin(turn)),
               FAN_STEM if depth >= 5 else FAN, 0.05 if depth >= 5 else 0)
        if depth <= 0:
            return
        for s in (-1, 1):
            fork(at, turn, nx, ny, ang + s * g.r.uniform(0.24, 0.4), ln * g.r.uniform(0.86, 1.0), depth - 1)

    for k, (at, ln) in enumerate((((0.02, 0.0), 0.092), ((-0.24, 0.17), 0.062), ((0.2, -0.2), 0.055))):
        fork(at, base + 0.25 * k, 0.0, 0.03, 0.05 * (-1) ** (var + k), ln + 0.004 * var, 5 if k else 6)
    return g


def anemones_item(cooked, seed):
    g = Grid(0.005, seed)
    for x, z in ((-0.045, -0.01), (0.045, 0.015)):
        anemone(g, (x, 0.0, z), 0.045, cooked)
    return grid_boxes(g)


def sponge_item(seed):
    g = Grid(0.007, seed)
    branch(g, (0.0, 0.0, 0.0), (0.0, 1.0, 0.0), 0.042, 3, SPONGE, 0.014)
    for k in sorted(g.c):
        g.c[k] = g.pick(SPONGE * 6 + SPONGE_PORE)
    # Lying down: its height turned along z.
    g.c = {(x, z - min(k[2] for k in g.c), y): c for (x, y, z), c in g.c.items()}
    return grid_boxes(g)


PLANT_MODELS = {"anemones": anemones, "sea_sponges": sea_sponges, "sea_fans": sea_fans}


def lighter(entry):
    """The same stand in cells twice as large, for looking at from further off
    than about 14 m (the "far" list in data/textures/sea_places.json): a cell
    where at least 2 of its 8 small ones are filled, in their mean colour, so
    tentacles and fans stay open. About a quarter of the triangles."""
    big = {}
    for x, y, z, *col in entry["c"]:
        big.setdefault((x // 2, y // 2, z // 2), []).append(col)
    cells = [[*k, *(round(sum(c[i] for c in cs) / len(cs)) for i in range(3))] for k, cs in sorted(big.items()) if len(cs) >= 2]
    return {"v": entry["v"] * 2, "o": entry["o"], "c": cells}


def plant_models():
    out = {}
    for sp, fn in PLANT_MODELS.items():
        for var in (1, 2):
            key = "plant.%s_mature_%d" % (sp, var)
            out[key] = fn("mature", var).entry()
            out[key + "_lod1"] = lighter(out[key])
    return out


def items():
    return {"anemones_raw": anemones_item(False, 61), "anemones_cooked": anemones_item(True, 62), "sea_sponge": sponge_item(63)}


def merge(path, more, drop=()):
    with open(path) as f:
        data = json.load(f)
    for k in [k for k in data if any(k.startswith(d) for d in drop)]:
        del data[k]
    data.update(more)
    with open(path, "w") as f:
        f.write("{\n")
        keys = list(data)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


def coat(sp):
    src, pal = COATS[sp]
    im = Image.open(ENT + "surface_coat_%s.png" % src).convert("RGB")
    lums = [_lum(p) for p in im.getdata()]
    lo, hi = min(lums), max(lums)
    out = Image.new("RGB", im.size)
    out.putdata([_ramp(pal, (v - lo) / max(1.0, hi - lo)) for v in lums])
    out.save(ENT + "surface_coat_%s.png" % sp)


def write():
    merge(PLANTS, plant_models(),
          ["plant.%s_" % sp for sp in PLANT_MODELS])
    it = items()
    merge(SEA, it)
    for k, bx in it.items():
        voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(38)).save(ITEMS + k + ".png")
    for sp in COATS:
        coat(sp)


def previews(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    tiles = [voxel_icons.render(fn("mature", var).entry(), size=400, ss=2, lay=False, pitch=math.radians(28)) for fn in PLANT_MODELS.values() for var in (1, 2)]
    tiles += [voxel_icons.render(boxes_to_cells(bx), size=400, ss=2, lay=False, pitch=math.radians(38)) for bx in items().values()]
    s = Image.new("RGBA", (400 * 3, 400 * 3), (64, 92, 100, 255))
    for i, im in enumerate(tiles):
        s.alpha_composite(im, ((i % 3) * 400, (i // 3) * 400))
    s.convert("RGB").save(os.path.join(out_dir, "reef_growth.jpg"), quality=90)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] != "--write":
        previews(sys.argv[1])
    else:
        write()
    print("sea places art done")
