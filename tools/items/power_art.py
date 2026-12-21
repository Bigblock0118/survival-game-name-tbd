"""Voxel art for mechanical power: shafts, gear boxes, belt pulleys and rope belts, and
the machines they drive (Block, 2026-12-21; questions 1520-1523).

One source for every look, in the same blocky style as the mills (tools/items/mill_art.py,
whose Grid and helpers this reuses):
- The full-size placed models, part by part, as cells (assets/models/power_models.json,
  read by DriveViews): each part about its pivot, so the game only turns or lifts a node.
  Still parts (bearings, frames, cases) cast shadows; moving ones (the shaft, the cog,
  the pulley wheel, the cams, the stamps, the drum's wheel, the jack's whirls) don't.
- The items lying on the ground (assets/models/voxel_items_power.json, merged by VoxelItems)
  and their icons (assets/textures/items/<id>.png).
- A preview sheet when asked (--preview DIR).

Local axes: a shaft or pulley lies along +X; a machine's drive comes in along X; a rope
walk's walk runs along +Z from the jack.

Run from the repository root: python3 tools/items/power_art.py [--preview DIR]
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402
from mill_art import (Grid, PLANK, PLANK_D, POST, AXLE, STONE, STONE_D, GRAIN,  # noqa: E402
                      part_entry, merge_cells, centred, toned)

SHAFT_Y = 0.5   # survival.json power.shaft_m
ROPE = [(176, 150, 102), (166, 141, 95), (184, 158, 108)]
IRON_D = [(84, 74, 64)]
STRAW = [(206, 184, 118), (196, 174, 108)]


def bearings(g=None):
    """Two low trestles holding the shaft's ends, a greased block on each
    (drawn into `g` when given, at its cell size)."""
    g = g if g is not None else Grid()
    for x in (-0.4, 0.3):
        g.box((x, 0.0, -0.2), (x + 0.1, 0.1, 0.2), POST)            # foot
        g.box((x, 0.1, -0.05), (x + 0.1, SHAFT_Y - 0.1, 0.05), POST)  # leg
        g.box((x - 0.02, SHAFT_Y - 0.12, -0.12), (x + 0.12, SHAFT_Y - 0.06, 0.12), PLANK_D)  # bearing block
    return g


def shaft_rod():
    """A metre of eight-sided shaft about its centre line, with a pegged mark
    so its turning shows."""
    g = Grid()
    g.box((-0.5, -0.08, -0.08), (0.5, 0.08, 0.08), AXLE)
    g.box((-0.05, 0.08, -0.03), (0.05, 0.12, 0.03), PLANK)
    return g


def gear_frame():
    """The square frame of a gear box, open so the cogs show, with a stub
    shaft out of each side."""
    g = Grid()
    for x in (-0.45, 0.35):
        for z in (-0.45, 0.35):
            g.box((x, 0.0, z), (x + 0.1, 0.95, z + 0.1), POST)
    for y in (0.0, 0.85):
        g.box((-0.45, y, -0.45), (0.45, y + 0.1, -0.35), PLANK_D)
        g.box((-0.45, y, 0.35), (0.45, y + 0.1, 0.45), PLANK_D)
        g.box((-0.45, y, -0.45), (-0.35, y + 0.1, 0.45), PLANK_D)
        g.box((0.35, y, -0.45), (0.45, y + 0.1, 0.45), PLANK_D)
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):   # stub shafts out to the sides
        a = (d[0] * 0.3, SHAFT_Y, d[1] * 0.3)
        b = (d[0] * 0.5, SHAFT_Y, d[1] * 0.5)
        g.rod(a, b, 0.07, AXLE)
    return g


def gear_cog():
    """The cog wheel lying flat about its hub (origin), turning about Y, with
    pegged cogs standing up round its rim and the lantern pinion's staves."""
    g = Grid()
    r = 0.3
    for i in range(-4, 4):
        for k in range(-4, 4):
            x, z = (i + 0.5) * 0.1, (k + 0.5) * 0.1
            if math.hypot(x, z) <= r:
                g.put_pt((x, -0.05, z), PLANK)
    for n in range(10):
        t = math.radians(n * 36)
        g.put_pt((r * math.cos(t), 0.05, r * math.sin(t)), PLANK_D)
    g.rod((0, -0.25, 0), (0, 0.3, 0), 0.05, AXLE)
    return g


def pulley_wheel():
    """A grooved wheel on a short shaft about its hub (origin), turning about
    the X axis."""
    g = Grid()
    r = 0.3
    for x in (-0.1, 0.0):
        for j in range(-4, 4):
            for k in range(-4, 4):
                y, z = (j + 0.5) * 0.1, (k + 0.5) * 0.1
                d = math.hypot(y, z)
                if d <= r and not (x == -0.1 and d > r - 0.1 and False):
                    g.put_pt((x + 0.05, y, z), PLANK if d < r - 0.08 else PLANK_D)
    g.box((-0.5, -0.06, -0.06), (0.5, 0.06, 0.06), AXLE)
    return g


def rope_segment():
    """A metre of rope along +Z from the origin (a belt strand or a strand on
    the walk; the view stretches it to length)."""
    g = Grid()
    g.box((-0.03, -0.03, 0.0), (0.03, 0.03, 1.0), ROPE)
    return g


# --- clutch -------------------------------------------------------------------
# Block, question 1473: a mill grinding takes all its power, so a clutch is
# needed to send it down the shafts. A dog clutch: two shaft halves whose
# facing ends are cut into dogs, a collar slid along by a forked lever.

# Drawn in finer 5 cm cells, so the dogs read (Block, 2026-12-21: "Clutch
# visually isn't detailed enough to tell what it is doing"). The driving half
# ends in a dark flange with four square dogs; the sliding half is a light
# flange with four dogs that drop between them, on a hub with an iron-ringed
# groove. Thrown out, the sliding half stands back and a clear gap opens
# between the two rings of dogs.

CV = 0.05                       # cell size of the clutch's parts
GAP_X = -0.12                   # where the two rings of dogs meet, along the shaft
COLLAR_IN = 0.0                 # the sliding half's offset, thrown in (dogs meshed)
COLLAR_OUT = 0.2                # and thrown out (slid back, a gap between the dogs)
LEVER_AT = (0.105, 0.08, 0.34)  # the lever's pivot pin on its foot (local)
LEVER_TILT = 0.24               # radians the lever leans either way (DriveViews.LEVER_TILT)
LEATHER = [(150, 96, 60)]
IRON = [(70, 66, 62), (78, 74, 70)]
WOOD_L = [(196, 166, 118), (188, 158, 110)]   # the sliding half, pale so the two halves part clearly
WOOD_R = [(150, 84, 50), (142, 78, 46)]       # the driving half, reddish
FLANGE_R = 0.18
DOG_R = 0.12


def _disc(g, x0, x1, r, col, rim=None):
    """A disc across the shaft (YZ) from x0 to x1, radius r, its rim one cell in `rim`."""
    n = int(math.ceil(r / g.v))
    for j in range(-n, n):
        for k in range(-n, n):
            y, z = (j + 0.5) * g.v, (k + 0.5) * g.v
            d = math.hypot(y, z)
            if d <= r:
                g.box((x0, y - g.v * 0.5, z - g.v * 0.5), (x1, y + g.v * 0.5, z + g.v * 0.5), rim if rim and d > r - g.v else col)


def _dogs(g, x0, x1, start_deg, col):
    """Four square dogs round the shaft from x0 to x1, the first at start_deg."""
    for n in range(4):
        t = math.radians(start_deg + n * 90)
        y, z = DOG_R * math.sin(t), DOG_R * math.cos(t)
        g.box((x0, y - 0.05, z - 0.05), (x1, y + 0.05, z + 0.05), col)


def clutch_frame():
    """The bearings, and a foot beside the shaft with cheeks and a pin for the lever."""
    g = bearings(Grid(CV))
    px, py, pz = LEVER_AT
    g.box((px - 0.15, 0.0, pz - 0.1), (px + 0.15, 0.05, pz + 0.1), POST)                # the foot
    for dz in (-0.075, 0.075):
        g.box((px - 0.05, 0.05, pz + dz - 0.025), (px + 0.05, py + 0.05, pz + dz + 0.025), PLANK_D)   # the cheeks
    g.box((px - 0.025, py - 0.025, pz - 0.1), (px + 0.025, py + 0.025, pz + 0.1), IRON)    # the pin
    return g


def clutch_rod():
    """The driving half about the shaft's centre line (along X): the shaft,
    a dark flange and its four dogs reaching to the meeting point, and the
    driven shaft beyond on which the sliding half rides."""
    g = Grid(CV)
    g.box((-0.5, -0.05, -0.05), (0.5, 0.05, 0.05), AXLE)
    _disc(g, GAP_X - 0.15, GAP_X - 0.1, FLANGE_R, WOOD_R)
    _dogs(g, GAP_X - 0.1, GAP_X, 0, WOOD_R)
    return g


def clutch_collar():
    """The sliding half about the meeting point (origin at GAP_X on the shaft):
    four light dogs pointing back between the driving half's, its flange, and a
    hub with an iron-ringed groove the lever's fork rides in."""
    g = Grid(CV)
    _dogs(g, -0.1, 0.0, 45, WOOD_L)
    _disc(g, 0.0, 0.05, FLANGE_R, WOOD_L)
    _disc(g, 0.05, 0.2, 0.1, WOOD_L)
    _disc(g, 0.1, 0.15, 0.12, IRON)                                   # the groove's iron ring
    return g


def clutch_lever():
    """The lever about its pivot pin (origin), standing up, leaning about Z: a
    leather-bound grip up top, and an arm at shaft height ending in an iron
    fork whose two prongs ride in the sliding half's groove."""
    g = Grid(CV)
    g.box((-0.025, -0.05, -0.025), (0.025, 0.95, 0.025), POST)        # the lever
    g.box((-0.04, 0.8, -0.04), (0.04, 0.97, 0.04), LEATHER)            # its grip
    arm = SHAFT_Y - LEVER_AT[1]
    zc = -LEVER_AT[2]                                                  # the shaft's centre, from the pivot
    g.box((-0.025, arm - 0.025, zc + 0.2), (0.025, arm + 0.025, 0.0), POST)   # the arm in toward the shaft
    g.box((-0.025, arm - 0.1, zc + 0.2), (0.025, arm + 0.1, zc + 0.25), IRON)   # the fork's crosshead
    for sy in (1, -1):   # its two prongs, into the groove either side of the shaft's top and bottom
        g.box((-0.025, arm + sy * 0.075 - 0.025, zc + 0.1), (0.025, arm + sy * 0.075 + 0.025, zc + 0.2), IRON)
    return g


# --- stamp mill ---------------------------------------------------------------

CAM_Y = 1.6


def stamp_frame():
    """Two uprights with guide rails for three stamps, a plank mortar box at
    the foot where the stamps fall, the camshaft's bearings."""
    g = Grid()
    for x in (-0.5, 0.4):
        g.box((x, 0.0, -0.4), (x + 0.1, 2.4, -0.3), POST)
        g.box((x, 0.0, 0.3), (x + 0.1, 2.4, 0.4), POST)
        g.box((x, 0.0, -0.4), (x + 0.1, 0.1, 0.4), POST)
    for y in (1.0, 2.2):   # guide rails front and back
        g.box((-0.5, y, -0.12), (0.5, y + 0.08, -0.06), PLANK_D)
        g.box((-0.5, y, 0.06), (0.5, y + 0.08, 0.12), PLANK_D)
    g.box((-0.5, 0.0, -0.3), (0.5, 0.35, 0.3), PLANK)          # the mortar box
    g.clear((-0.4, 0.15, -0.2), (0.4, 0.36, 0.2))
    g.box((-0.4, 0.1, -0.2), (0.4, 0.15, 0.2), STONE_D)        # its stone bed
    for x in (-0.5, 0.4):
        g.box((x, CAM_Y - 0.1, -0.42), (x + 0.1, CAM_Y + 0.1, -0.22), PLANK_D)   # camshaft bearings (behind the stamps)
    return g


def stamp_cams():
    """The camshaft about its centre line (along X), behind the stamps, with
    a two-lobed cam under each stamp's tappet."""
    g = Grid()
    g.box((-0.5, -0.07, -0.07), (0.5, 0.07, 0.07), AXLE)
    for n, x in enumerate((-0.3, 0.0, 0.3)):
        for s in (1, -1):
            t = n * 1.0
            dy, dz = math.sin(t) * s, math.cos(t) * s
            g.rod((x, 0, 0), (x, dy * 0.2, dz * 0.2), 0.05, PLANK_D)
    return g


def stamp_stem():
    """One stamp: a squared stem with a tappet to catch the cam and a stone
    shoe at its foot, standing on the shoe's sole (origin)."""
    g = Grid()
    g.box((-0.08, 0.0, -0.08), (0.08, 0.2, 0.08), STONE)      # the shoe
    g.box((-0.05, 0.2, -0.05), (0.05, 1.9, 0.05), POST)       # the stem
    g.box((-0.05, 1.35, -0.18), (0.05, 1.42, -0.05), PLANK_D)  # the tappet, out toward the cams
    return g


# --- threshing drum -----------------------------------------------------------


def thresher_case():
    """The boarded case: the drum's hood on legs with a sloping feed board,
    the fan's case below with its spout, straw board at the back."""
    g = Grid()
    for x in (-0.45, 0.35):
        for z in (-0.4, 0.3):
            g.box((x, 0.0, z), (x + 0.1, 0.6, z + 0.1), POST)
    g.box((-0.45, 0.55, -0.4), (0.45, 1.15, 0.4), PLANK)          # drum hood
    g.clear((-0.35, 0.65, -0.3), (0.35, 1.2, 0.3))
    g.box((-0.45, 1.05, -0.4), (0.45, 1.15, -0.3), PLANK_D)
    for s in range(5):   # the feed board sloping in at the front
        g.box((-0.35, 1.1 + s * 0.04, -0.45 - s * 0.08), (0.35, 1.14 + s * 0.04, -0.37 - s * 0.08), PLANK)
    g.box((-0.4, 0.1, -0.35), (0.4, 0.5, 0.3), PLANK_D)          # fan case
    g.box((-0.15, 0.1, 0.3), (0.15, 0.3, 0.5), PLANK)             # grain spout
    g.box((-0.35, 0.9, 0.4), (0.35, 0.95, 0.75), STRAW)           # straw shaken out the back
    return g


def thresher_drum():
    """The drum with its beater bars about its axle (origin), turning about X,
    seen in the open hood, and a drive wheel on the axle's end."""
    g = Grid()
    for n in range(6):
        t = math.radians(n * 60)
        y, z = 0.22 * math.sin(t), 0.22 * math.cos(t)
        g.box((-0.3, y - 0.04, z - 0.04), (0.3, y + 0.04, z + 0.04), PLANK_D)
    g.box((-0.5, -0.05, -0.05), (0.5, 0.05, 0.05), AXLE)
    for j in range(-3, 3):
        for k in range(-3, 3):
            y, z = (j + 0.5) * 0.1, (k + 0.5) * 0.1
            if math.hypot(y, z) <= 0.28:
                g.put_pt((0.47, y, z), PLANK)
    return g


# --- rope walk jack -----------------------------------------------------------

JACK_Y = 0.9


def jack_frame():
    """The jack: a stout post and plank head facing down the walk (+Z), braced
    behind, with the drive's stub shaft out of the side."""
    g = Grid()
    g.box((-0.15, 0.0, -0.2), (0.15, 1.3, 0.0), POST)
    g.box((-0.45, 0.65, 0.0), (0.45, 1.25, 0.1), PLANK)    # the head board the whirls turn in
    g.rod((0.0, 0.0, -0.55), (0.0, 1.0, -0.15), 0.05, POST)  # brace
    g.box((-0.4, 0.0, -0.6), (0.4, 0.1, 0.3), POST)          # sill
    g.rod((0.15, SHAFT_Y, -0.1), (0.5, SHAFT_Y, -0.1), 0.06, AXLE)
    g.rod((-0.15, SHAFT_Y, -0.1), (-0.5, SHAFT_Y, -0.1), 0.06, AXLE)
    return g


def jack_whirls():
    """Three hooked whirls on a plate turning together about the walk's axis
    (Z) through the origin."""
    g = Grid()
    for j in range(-3, 3):
        for i in range(-3, 3):
            x, y = (i + 0.5) * 0.1, (j + 0.5) * 0.1
            if math.hypot(x, y) <= 0.27:
                g.put_pt((x, y, 0.15), PLANK_D)
    for n in range(3):
        t = math.radians(90 + n * 120)
        x, y = 0.16 * math.cos(t), 0.16 * math.sin(t)
        g.rod((x, y, 0.15), (x, y, 0.35), 0.03, IRON_D)
        g.put_pt((x, y + 0.04, 0.35), IRON_D)
    return g


def walk_top():
    """The laying top: a grooved cone of wood the strands close behind, on a
    little sledge, set down the walk."""
    g = Grid()
    g.box((-0.25, 0.0, -0.2), (0.25, 0.1, 0.2), POST)
    for s in range(4):
        r = 0.22 - s * 0.04
        g.box((-r, 0.1 + s * 0.1, -0.1), (r, 0.2 + s * 0.1, 0.1), PLANK)
    return g


# --- export -------------------------------------------------------------------


def strand(a, b):
    """A rope strand from a to b (for the preview; the game stretches the rope part)."""
    g = Grid()
    g.rod(a, b, 0.03, ROPE)
    return g


def scaled(g, f, v=0.03):
    out = Grid(v)
    s = g.v * f
    for k, col in g.c.items():   # each cell as a solid little box, so no holes open up
        out.box((k[0] * s, k[1] * s, k[2] * s), ((k[0] + 1) * s, (k[1] + 1) * s, (k[2] + 1) * s), col)
    return out


def write_lines(path, d):
    with open(path, "w") as f:
        f.write("{\n")
        keys = list(d)
        for n, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(d[k], separators=(",", ":")), "," if n < len(keys) - 1 else ""))
        f.write("}\n")


def main():
    preview = None
    if "--preview" in sys.argv:
        preview = sys.argv[sys.argv.index("--preview") + 1]
    parts = {
        "bearings": bearings(), "shaft": shaft_rod(), "gear.frame": gear_frame(), "gear.cog": gear_cog(),
        "pulley.wheel": pulley_wheel(), "rope": rope_segment(),
        "clutch.frame": clutch_frame(), "clutch.rod": clutch_rod(), "clutch.collar": clutch_collar(), "clutch.lever": clutch_lever(),
        "stamp.frame": stamp_frame(), "stamp.cams": stamp_cams(), "stamp.stem": stamp_stem(),
        "thresher.case": thresher_case(), "thresher.drum": thresher_drum(),
        "jack.frame": jack_frame(), "jack.whirls": jack_whirls(), "walk.top": walk_top(),
    }
    models = {"_about": "Placed models of shafts, gear boxes, pulleys, rope belts and the machines they drive (DriveTrain, Machines, DriveViews), cells in voxel_icons' format {v, o, c: [i, j, k, r, g, b]}, each part about its pivot. Made by tools/items/power_art.py; regenerate, don't hand-edit."}
    for k, g in parts.items():
        models[k] = part_entry(g)
    # Where the moving parts' pivots sit on their piece (metres, local axes).
    models["_pivots"] = {"shaft": [0, SHAFT_Y, 0], "gear.cog": [0, SHAFT_Y, 0], "pulley.wheel": [0, SHAFT_Y, 0],
                         "clutch.rod": [0, SHAFT_Y, 0], "clutch.collar": [GAP_X + COLLAR_IN, SHAFT_Y, 0], "clutch.lever": list(LEVER_AT),
                         "stamp.cams": [0, CAM_Y, -0.32], "stamp.stem": [0, 0.15, 0], "thresher.drum": [0, 0.85, 0],
                         "jack.whirls": [0, JACK_Y, 0.0]}
    write_lines("assets/models/power_models.json", models)

    def place(*pieces):
        return merge_cells([(parts[k], off) for k, off in pieces])

    whole = {
        "line_shaft": place(("bearings", (0, 0, 0)), ("shaft", (0, SHAFT_Y, 0))),
        "gear_box": place(("gear.frame", (0, 0, 0)), ("gear.cog", (0, SHAFT_Y, 0))),
        "belt_pulley": place(("bearings", (0, 0, 0)), ("pulley.wheel", (0, SHAFT_Y, 0))),
        "drive_clutch": merge_cells([(parts["clutch.frame"], (0, 0, 0)), (parts["clutch.rod"], (0, SHAFT_Y, 0)),
                                     (parts["clutch.collar"], (GAP_X + COLLAR_IN, SHAFT_Y, 0)), (tilted(parts["clutch.lever"], LEVER_TILT), LEVER_AT)]),
        "stamp_mill": place(("stamp.frame", (0, 0, 0)), ("stamp.cams", (0, CAM_Y, -0.32)),
                            ("stamp.stem", (-0.3, 0.15, 0)), ("stamp.stem", (0.0, 0.35, 0)), ("stamp.stem", (0.3, 0.2, 0))),
        "threshing_drum": place(("thresher.case", (0, 0, 0)), ("thresher.drum", (0, 0.85, 0))),
        "rope_walk_jack": place(("jack.frame", (0, 0, 0)), ("jack.whirls", (0, JACK_Y, 0.0))),
    }
    # On the ground the small pieces lie as they are, the machines as a
    # scaled-down kit, so a dropped one reads as the thing it makes.
    sizes = {"line_shaft": 0.6, "gear_box": 0.5, "belt_pulley": 0.6, "drive_clutch": 0.6, "stamp_mill": 0.3, "threshing_drum": 0.4, "rope_walk_jack": 0.45}
    kits = {k: centred(scaled(g, sizes[k])) for k, g in whole.items()}
    ground = {"_about": "Cell models of the mechanical power items lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/power_art.py; regenerate, don't hand-edit."}
    for k, d in kits.items():
        ground[k] = {"v": d["v"], "o": [round(x, 4) for x in d["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in d["c"]], "src": "tools/items/power_art.py"}
    write_lines("assets/models/voxel_items_power.json", ground)
    for k, d in kits.items():
        voxel_icons.render(d, lay=False).save("assets/textures/items/%s.png" % k)
        print("icon", k, len(d["c"]), "cells")
    if preview:
        os.makedirs(preview, exist_ok=True)
        # A drive as it stands: a run of shafts, a gear box turning the corner,
        # a pulley belted across, and each machine at its end.
        run = merge_cells(
            [(parts["bearings"], (x, 0, 0)) for x in (-2, -1, 0)] + [(parts["shaft"], (x, SHAFT_Y, 0)) for x in (-2, -1, 0)]
            + [(parts["gear.frame"], (1, 0, 0)), (parts["gear.cog"], (1, SHAFT_Y, 0))]
            + [(parts["bearings"], (1, 0, z)) for z in (1, 2)] + [(parts["shaft"], (1, SHAFT_Y, z)) for z in (1, 2)])
        sheet = Image.new("RGBA", (1600, 1000), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        shots = [(run, "Shafts and a gear box turning the corner"), (whole["stamp_mill"], "Stamp mill"),
                 (whole["threshing_drum"], "Threshing drum and fan"), (whole["rope_walk_jack"], "Rope walk jack")]
        for n, (g, label) in enumerate(shots):
            im = voxel_icons.render(centred(g), size=380, ss=2, yaw=math.radians(35), pitch=math.radians(22), lay=False, margin=0.04)
            sheet.alpha_composite(im, (10 + n * 395, 40))
            dr.text((20 + n * 395, 14), label, fill=(40, 32, 24, 255))
        floor = Grid()
        floor.box((-0.6, 1.4, 2.4), (0.6, 1.5, 3.6), PLANK)
        belt = merge_cells([(floor, (0, 0, 0)), (parts["bearings"], (0, 0, 0)), (parts["pulley.wheel"], (0, SHAFT_Y, 0)),
                            (parts["bearings"], (0, 1.5, 3)), (parts["pulley.wheel"], (0, 1.5 + SHAFT_Y, 3))]
                           + [(strand((0.05, SHAFT_Y + dy, 0.0), (0.05, 1.5 + SHAFT_Y + dy, 3.0)), (0, 0, 0)) for dy in (0.3, -0.3)])
        walk = merge_cells([(parts["jack.frame"], (0, 0, 0)), (parts["jack.whirls"], (0, JACK_Y, 0)), (parts["walk.top"], (0, 0, 4.0))]
                           + [(parts["rope"], (x, JACK_Y, 0.35 + s)) for s in range(4) for x in (-0.04, 0.0, 0.04)])
        for n, (g, label) in enumerate([(belt, "Rope belt up to a floor"), (walk, "Rope walk laying")]):
            im = voxel_icons.render(centred(g), size=380, ss=2, yaw=math.radians(55), pitch=math.radians(18), lay=False, margin=0.04)
            sheet.alpha_composite(im, (10 + n * 395, 470))
            dr.text((20 + n * 395, 446), label, fill=(40, 32, 24, 255))
        for n, k in enumerate(kits):
            icon = Image.open("assets/textures/items/%s.png" % k).resize((112, 112), Image.NEAREST)
            sheet.alpha_composite(icon, (820 + (n % 3) * 250, 500 + (n // 3) * 230))
            dr.text((820 + (n % 3) * 250, 620 + (n // 3) * 230), k + " icon", fill=(40, 32, 24, 255))
        sheet.save(os.path.join(preview, "power_v1.png"))
        print("preview", os.path.join(preview, "power_v1.png"))
        clutch_preview(parts, preview)



def tilted(g, ang):
    """g's cells turned by ang about Z through the origin (each cell sampled
    at 8 points so the turned part has no holes)."""
    out = Grid(g.v)
    c, s = math.cos(ang), math.sin(ang)
    for k, col in g.c.items():
        for dx in (0.25, 0.75):
            for dy in (0.25, 0.75):
                for dz in (0.25, 0.75):
                    x, y, z = (k[0] + dx) * g.v, (k[1] + dy) * g.v, (k[2] + dz) * g.v
                    out.put_pt((x * c - y * s, x * s + y * c, z), col)
    return out


def clutch_preview(parts, preview):
    """The clutch thrown in and out, close up from two sides and beside a
    waterwheel mill's house with its run going on to a stamp mill (Block,
    question 1473)."""
    from mill_art import water_house

    def fine(g):
        return g if g.v == CV else scaled(g, 1.0, CV)

    def clutch(state, at=(0, 0, 0)):
        ang = LEVER_TILT if state else -LEVER_TILT
        lv = (at[0] + LEVER_AT[0], at[1] + LEVER_AT[1], at[2] + LEVER_AT[2])
        cx = GAP_X + (COLLAR_IN if state else COLLAR_OUT)
        return [(parts["clutch.frame"], at), (parts["clutch.rod"], (at[0], at[1] + SHAFT_Y, at[2])),
                (parts["clutch.collar"], (at[0] + cx, at[1] + SHAFT_Y, at[2])), (tilted(parts["clutch.lever"], ang), lv)]

    sheet = Image.new("RGBA", (1600, 1640), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    views = [(180, 6, "side on, the lever behind"), (215, 28, "from the front"), (-30, 26, "from the lever's side")]
    for n, (state, label) in enumerate([(True, "THROWN IN: the dogs mesh, so the far shaft turns with the near one"),
                                        (False, "THROWN OUT: the lever is pulled, the light half slides back, a gap opens between the dogs")]):
        g = centred(merge_cells(clutch(state)))
        dr.text((30, 18 + n * 440), label, fill=(40, 32, 24, 255))
        for m, (yaw, pitch, side) in enumerate(views):
            im = voxel_icons.render(g, size=400, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
            sheet.alpha_composite(im, (20 + m * 420, 56 + n * 440))
            dr.text((30 + m * 420, 40 + n * 440), side, fill=(40, 32, 24, 255))
    icon = Image.open("assets/textures/items/drive_clutch.png").resize((128, 128), Image.NEAREST)
    sheet.alpha_composite(icon, (1340, 120))
    dr.text((1340, 260), "drive_clutch icon", fill=(40, 32, 24, 255))
    for n, (state, label) in enumerate([(True, "In, beside a mill: the stones lift out, the power goes down the shaft"),
                                        (False, "Out: the millstones grind, the shaft stands")]):
        run = [(water_house(), (0, 0, 0))] + clutch(state, (1, 0, 0))
        run += [(parts["bearings"], (2, 0, 0)), (parts["shaft"], (2, SHAFT_Y, 0))]
        run = [(fine(g), off) for g, off in run]
        im = voxel_icons.render(centred(merge_cells(run)), size=740, ss=2, yaw=math.radians(210), pitch=math.radians(22), lay=False, margin=0.03)
        sheet.alpha_composite(im, (20 + n * 790, 920))
        dr.text((30 + n * 790, 900), label, fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "clutch_v2.png"))
    print("preview", os.path.join(preview, "clutch_v2.png"))


if __name__ == "__main__":
    main()
