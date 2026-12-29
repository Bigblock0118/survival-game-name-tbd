"""Voxel art for starfish, cockles, razor clams and the empty shells on the
beach (asked for by Kyle, 2026-12-24: "we need to add star fish ad clams",
"also shells around maybe one can be made into a knife for carving").

- Voxel models of the shore patches (plant.<species>_mature_<n>): starfish
  on the sand, a cockle bed, a razor clam bed and empty shells washed up
  on the beach, merged into assets/models/voxel_plants.json like
  sea_life_art.py's (one entry a line; every other entry kept). Their far
  sprites come from tools/plants/far_sprites.py afterwards.
- Box models of the items lying on the ground, merged into
  assets/models/voxel_items_sea.json, and their 64 px icons.

The shells are about twice life size (Kyle, 2026-12-28: "make all the
shellfish and shells bigger"), with fewer to a patch; the shell items on the
ground are drawn BIG times their sculpted size. Starfish keep theirs.

Run from the repository root:
    python3 -I tools/items/shellfish_art.py PREVIEW_DIR   (pictures only)
    python3 -I tools/items/shellfish_art.py --write [--icons]   (--icons: the inventory icons too)
    python3 -I tools/plants/far_sprites.py beach_shells,cockle_bed,razor_bed,starfish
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
from shell_shapes import cockle, mussel, mussel_valve, razor  # noqa: E402

BIG = 1.9     # how much larger than sculpted a shell item lies on the ground

# The common starfish (Asterias rubens): orange to brown, a few purple;
# a row of pale knobs down each arm.
STAR = [(196, 104, 52), (182, 92, 46), (208, 118, 62)]
STAR_PURPLE = [(140, 72, 96), (126, 62, 86), (152, 84, 108)]
STAR_KNOB = [(234, 186, 128), (224, 172, 116)]
MEAT_RAW = [(226, 200, 160), (214, 186, 146)]
MEAT_COOKED = [(222, 150, 84), (208, 136, 74)]
MEAT_BOILED = [(236, 186, 130), (228, 174, 118)]
HOLE = [(92, 82, 62), (80, 72, 54)]
WRACK = [(106, 88, 36), (96, 78, 30)]
STONE = [(118, 114, 106), (104, 100, 94), (132, 128, 120)]


def star(g, c, yaw, r, cols=None, knob=None, lift=0.0):
    """A five-armed starfish lying on the bed, arms r long, a little curled."""
    cols = cols or STAR
    knob = knob or STAR_KNOB
    v = g.v
    n = int(r / v)
    for k in range(5):
        a = yaw + k * math.tau / 5 + g.r.uniform(-0.12, 0.12)
        bend = g.r.uniform(-0.25, 0.25)
        for t in range(n + 1):
            f = t / max(1, n)
            aa = a + bend * f * f
            w = max(0.6, 2.6 * (1.0 - f) + 0.6)
            cx = c[0] + math.cos(aa) * t * v
            cz = c[2] + math.sin(aa) * t * v
            up = lift * f * f       # a curled arm tip
            for s in range(-int(w), int(w) + 1):
                px = cx - math.sin(aa) * s * v
                pz = cz + math.cos(aa) * s * v
                g.put(px, c[1] + up, pz, g.pick(cols))
                if f < 0.65 and abs(s) < w - 1:
                    g.put(px, c[1] + v + up, pz, g.pick(knob if s == 0 and t % 2 == 0 else cols))
    for a in range(-2, 3):
        for b in range(-2, 3):
            if a * a + b * b <= 5:
                g.put(c[0] + a * v, c[1] + v, c[2] + b * v, g.pick(cols))
    g.put(c[0], c[1] + 2 * v, c[2], g.pick(knob))


def hole(g, x, z, slot=False, yaw=0.0):
    """A siphon hole in the sand: a dark dimple (a keyhole slot for a razor)."""
    v = g.v
    pts = [(0, 0)]
    if slot:
        pts = [(math.cos(yaw) * k, math.sin(yaw) * k) for k in (-1, 0, 1)]
    for a, b in pts:
        g.put(x + a * v, 0.0, z + b * v, g.pick(HOLE))


# --- the shore patches ------------------------------------------------------

def starfish(stage, var):
    """One to three starfish on the sand, now and then a purple one."""
    g = Grid(0.006, 3100 + var)
    spots = [(0.0, 0.0), (-0.16, 0.12), (0.17, -0.1)][: 1 + var]
    for k, p in enumerate(spots):
        cols = STAR_PURPLE if (k == 1 and var == 2) else STAR
        star(g, (p[0], 0.0, p[1]), g.r.uniform(0, math.tau), g.r.uniform(0.06, 0.085), cols, lift=0.012 * (k % 2))
    if var == 1:
        g.ball((0.14, 0.012, 0.12), 0.03, STONE, squash=0.5)
    return g


def cockle_bed(stage, var):
    """Cockles in the sand: the tops of a few shells showing, the dimples of
    others' siphons, and an empty valve or two lying on the top."""
    g = Grid(0.0065, 3200 + var)
    for k in range(6 + var * 2):
        x, z = g.r.uniform(-0.18, 0.18), g.r.uniform(-0.18, 0.18)
        cockle(g, (x, 0.0, z), g.r.uniform(0, math.tau), g.r.uniform(0.034, 0.044), closed=True, buried=2)
    for k in range(8):
        x, z = g.r.uniform(-0.22, 0.22), g.r.uniform(-0.22, 0.22)
        hole(g, x, z)
        hole(g, x + 0.013, z)
    for k in range(var + 1):
        cockle(g, (g.r.uniform(-0.15, 0.15), 0.0, g.r.uniform(-0.15, 0.15)), g.r.uniform(0, math.tau), 0.036, closed=False, cupped_up=(k == 0))
    return g


def razor_bed(stage, var):
    """Razor clams in the sand: keyhole slots where they've drawn down, one
    or two tips showing, and an empty shell washed on the top."""
    g = Grid(0.0075, 3300 + var)
    for k in range(7 + var):
        hole(g, g.r.uniform(-0.22, 0.22), g.r.uniform(-0.22, 0.22), slot=True, yaw=g.r.uniform(0, math.pi))
    for k in range(var + 1):
        x, z = g.r.uniform(-0.15, 0.15), g.r.uniform(-0.15, 0.15)
        a = g.r.uniform(0, math.tau)
        razor(g, (x, 0.0, z), a, 0.058, closed=True, pitch=math.radians(70))
    for k in range(2):
        razor(g, (-0.1, 0.0, -0.1 + 0.18 * k), g.r.uniform(-0.45, 0.45), 0.24, closed=False, inside_up=(k == 1))
    return g


def beach_shells(stage, var):
    """Empty shells washed up along the tide line: cockle valves, a razor
    shell or two, a mussel shell and a strand of dried wrack."""
    g = Grid(0.007, 3400 + var)
    for k in range(4 + var * 2):
        cockle(g, (g.r.uniform(-0.2, 0.2), 0.0, g.r.uniform(-0.2, 0.2)), g.r.uniform(0, math.tau), g.r.uniform(0.034, 0.044), closed=False, cupped_up=(k % 2 == 0))
    for k in range(var + 1):
        razor(g, (-0.12, 0.0, -0.14 + 0.24 * k), g.r.uniform(-0.45, 0.45), 0.24, closed=False, inside_up=(k == 1))
    for k in range(2):
        (mussel_valve if k else mussel)(g, (g.r.uniform(-0.17, 0.17), 0.0, g.r.uniform(-0.17, 0.17)), g.r.uniform(0, math.tau), 0.052)
    a = g.r.uniform(0, math.tau)
    g.line((-0.2 * math.cos(a), 0.0, -0.2 * math.sin(a)), (0.05 * math.cos(a), 0.0, 0.05 * math.sin(a)), WRACK, w=0.007)
    return g


SHORE = {"starfish": starfish, "cockle_bed": cockle_bed, "razor_bed": razor_bed, "beach_shells": beach_shells}


def write_plants():
    with open(PLANTS) as f:
        data = json.load(f)
    for sp, fn in SHORE.items():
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

def grid_boxes(g, big=BIG):
    """A Grid's cells as voxel_items' box list, centred on x and z, base at 0,
    `big` times the size."""
    v = g.v * big
    xs = [k[0] for k in g.c]; zs = [k[2] for k in g.c]; ys = [k[1] for k in g.c]
    ox = (min(xs) + max(xs) + 1) / 2.0; oz = (min(zs) + max(zs) + 1) / 2.0; oy = min(ys)
    out = []
    for (x, y, z), c in sorted(g.c.items()):
        out.append([round((x - ox) * v, 4), round((y - oy) * v, 4), round((z - oz) * v, 4),
                    round((x - ox + 1) * v, 4), round((y - oy + 1) * v, 4), round((z - oz + 1) * v, 4)] + list(c))
    return out


def starfish_item(cols, seed):
    g = Grid(0.006, seed)
    star(g, (0.0, 0.0, 0.0), 0.3, 0.075, cols, knob=STAR_KNOB if cols is STAR else [tuple(min(255, ch + 30) for ch in cols[0])])
    return grid_boxes(g, 1.0)


def cockles_item(meat, seed):
    g = Grid(0.0025, seed)
    spots = [(-0.02, -0.012), (0.02, -0.01), (0.0, 0.022), (0.03, 0.03)]
    for k, p in enumerate(spots):
        if meat:
            # opened by the heat: two valves side by side, the meat between
            a = g.r.uniform(0, math.tau)
            cockle(g, (p[0] * 1.4, 0.0, p[1] * 1.4), a, 0.016, closed=False, cupped_up=True)
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    if True:
                        g.put(p[0] * 1.4 + dx * g.v, 0.005, p[1] * 1.4 + dz * g.v, g.pick(meat))
        else:
            cockle(g, (p[0], 0.0, p[1]), g.r.uniform(0, math.tau), 0.016, closed=True)
    return grid_boxes(g)


def razors_item(meat, seed):
    g = Grid(0.004, seed)
    for k, z in enumerate((-0.012, 0.012)):
        razor(g, (-0.065, 0.0, z), 0.0 + (0.08 if k else -0.05), 0.13, closed=True, meat=meat or MEAT_RAW if k == 0 else meat)
    return grid_boxes(g)


def cockle_shell_item(seed):
    g = Grid(0.0025, seed)
    cockle(g, (0.0, 0.0, 0.0), 0.4, 0.02, closed=False, cupped_up=False)
    return grid_boxes(g)


def razor_shell_item(seed):
    g = Grid(0.004, seed)
    razor(g, (-0.07, 0.0, 0.0), 0.0, 0.14, closed=False, inside_up=True)
    return grid_boxes(g)


def items():
    return {
        "starfish": starfish_item(STAR, 21),
        "cockles_raw": cockles_item(None, 23),
        "cockles_cooked": cockles_item(MEAT_COOKED, 24),
        "cockles_boiled": cockles_item(MEAT_BOILED, 25),
        "razor_clams_raw": razors_item(None, 26),
        "razor_clams_cooked": razors_item(MEAT_COOKED, 27),
        "razor_clams_boiled": razors_item(MEAT_BOILED, 28),
        "cockle_shell": cockle_shell_item(29),
        "razor_shell": razor_shell_item(30),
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
        if "--icons" in sys.argv:
            voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(38)).save(ITEMS + k + ".png")
    return it


def previews(out_dir):
    """Big renders for showing the models before they go in."""
    os.makedirs(out_dir, exist_ok=True)
    bg = (196, 182, 140, 255)   # wet sand
    tiles = []
    for sp, fn in SHORE.items():
        for var in (1, 2):
            g = fn("mature", var)
            # preview only: a square of wet sand under the patch, half a block a side
            sand = [(188, 172, 128), (180, 164, 120)]
            n = int(0.25 / g.v)
            for a in range(-n, n):
                for b in range(-n, n):
                    if (g.i(a * g.v), -1, g.i(b * g.v)) not in g.c:
                        g.c[(g.i(a * g.v), -1, g.i(b * g.v))] = sand[(a // 4 + b // 4) % 2]
            tiles.append(voxel_icons.render(g.entry(), size=480, ss=2, lay=False, pitch=math.radians(48)))
    s = Image.new("RGBA", (480 * 4, 480 * 2), bg)
    for i, im in enumerate(tiles):
        s.alpha_composite(im, ((i // 2) * 480, (i % 2) * 480))
    s.convert("RGB").save(os.path.join(out_dir, "8_shore_patches.jpg"), quality=92)
    it = items()
    tiles = [voxel_icons.render(boxes_to_cells(bx), size=256, ss=2, lay=False, pitch=math.radians(38)) for bx in it.values()]
    s = Image.new("RGBA", (256 * 5, 256 * 2), (70, 74, 90, 255))
    for i, im in enumerate(tiles):
        s.alpha_composite(im, ((i % 5) * 256, (i // 5) * 256))
    s.convert("RGB").save(os.path.join(out_dir, "9_shellfish_items.jpg"), quality=92)


def main():
    if len(sys.argv) > 1 and sys.argv[1] != "--write":
        previews(sys.argv[1])
        print("previews written to", sys.argv[1])
        return
    write_plants()
    write_items()
    print("shellfish art written")


if __name__ == "__main__":
    main()
