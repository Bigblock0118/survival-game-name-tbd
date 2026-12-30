"""Voxel art for automation step 3's edge runner mill (slice 4; Block, questions 100807,
101906 and 101911; docs/roadmap/automation.md): an upright granite runner stone rolling
round a round stone bed, its arm on an upright spindle turned from a level drive shaft by
a crown wheel and lantern under the bed; a wooden sweep pushes the stuff back under the
stone; a two-sided hopper (clay one side, grog the other) feeds the bed, and a lipped
spout lets pressed linseed oil run into the catch pot standing under it.
Worn as Block chose for made things (2026-12-29, "B: used": dirt in the joints, stains
and scratches, about today's brightness): the wood is darker low down and at its joints,
the bed is stained round the spout.

Run from the repo root:
  PYTHONPATH=tools/items python3 -B tools/items/edge_runner_art.py            in-game parts, ground model, icon
  PYTHONPATH=tools/items python3 -B tools/items/edge_runner_art.py --preview DIR   a preview sheet
The placed parts go to assets/models/power_models_edge_runner.json (merged into
DriveViews' parts), the item lying on the ground to assets/models/voxel_items_edge_runner.json.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

import voxel_icons  # noqa: E402
from mill_art import Grid, PLANK, PLANK_D, POST, AXLE, merge_cells, centred  # noqa: E402
from power_art import SHAFT_Y, scaled, shaft_rod, bearings  # noqa: E402
from drive_parts_art import _disc_x, _disc_y, FLOOR, walker, write_lines  # noqa: E402

V = 0.025
GRANITE = [(150, 148, 142), (140, 138, 133), (158, 156, 150), (134, 132, 128)]
GRANITE_D = [(112, 110, 106), (104, 102, 98)]
BED = [(170, 162, 148), (162, 154, 140), (176, 168, 154)]
BED_D = [(128, 120, 108)]
CLAY = [(150, 112, 88), (142, 106, 82)]
GROG = [(176, 96, 70), (168, 90, 64)]
BARK = [(104, 74, 50), (96, 68, 46), (112, 80, 54)]
SEED = [(150, 112, 66), (140, 104, 60)]
OIL = [(176, 140, 52), (166, 130, 46)]
POT = [(168, 110, 74), (158, 102, 68)]
POT_D = [(126, 78, 52)]

BED_R = 0.40        # the bed's outer radius (a one-block machine)
BED_Y0 = 0.62       # the bed's foot, on its frame
BED_Y1 = 0.74       # its floor, where the stone rolls
RIM_H = 0.08        # the raised rim round it
RUN_R = 0.25        # the runner stone's radius
RUN_W = 0.13        # its thickness
RUN_AT = 0.19       # how far out from the spindle it rolls
SPIN_TOP = 1.3
POT_Z = 0.37        # the catch pot stands under the spout, inside the block
POT_Y = 0.34        # its foot on a little stand, its mouth just under the spout
POT_R = 0.085


def _h(k, salt):
    """A steady hash of a cell, 0..1, so the wear lands the same every run."""
    n = (k[0] * 73856093) ^ (k[1] * 19349663) ^ (k[2] * 83492791) ^ (salt * 2654435761)
    n = (n ^ (n >> 13)) * 1274126177
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def worn(g, salt=1, low=0.18, chance=0.14):
    """Block's "used" look (2026-12-29): darker where it meets the ground and in its
    joints (a cell with an open face beside a filled one), and scattered stains."""
    out = {}
    for k, c in g.c.items():
        y = (k[1] + 0.5) * g.v
        f = 1.0
        if y < low:
            f *= 0.82 + 0.18 * (y / low)
        joint = sum(1 for d in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)) if (k[0] + d[0], k[1] + d[1], k[2] + d[2]) not in g.c)
        if joint >= 2 and _h(k, salt) < 0.35:
            f *= 0.86
        if _h(k, salt + 7) < chance:
            f *= 0.8 + 0.1 * _h(k, salt + 3)
        out[k] = tuple(int(round(ch * f)) for ch in c[:3])
    g.c = out
    return g


def frame():
    """Four posts and sills carrying the bed, the level shaft's bearings on both sides at
    the drive's height and the spindle's step bearing on the floor; the stand the catch
    pot sits on, under the spout."""
    g = Grid(V)
    for x in (-0.45, 0.37):
        for z in (-0.45, 0.37):
            g.box((x, 0.0, z), (x + 0.08, BED_Y0, z + 0.08), POST)
    for z in (-0.45, 0.37):
        g.box((-0.45, BED_Y0 - 0.07, z), (0.45, BED_Y0, z + 0.08), PLANK_D)
        g.box((-0.45, 0.0, z), (0.45, 0.06, z + 0.08), POST)
    for x in (-0.45, 0.37):
        g.box((x, BED_Y0 - 0.07, -0.45), (x + 0.08, BED_Y0, 0.45), PLANK_D)
    g.box((-0.45, 0.0, -0.06), (0.45, 0.06, 0.06), POST)                  # floor beam
    g.box((-0.08, 0.06, -0.08), (0.08, 0.12, 0.08), PLANK_D)              # step bearing
    for x in (-0.45, 0.37):                                              # the level shaft's bearings
        g.box((x, SHAFT_Y - 0.1, -0.1), (x + 0.08, SHAFT_Y + 0.1, 0.1), PLANK_D)
        g.box((x, 0.06, -0.04), (x + 0.08, SHAFT_Y - 0.1, 0.04), POST)
    # The catch pot's stand: a low box under the spout.
    g.box((-0.1, 0.0, POT_Z - 0.1), (0.1, POT_Y, POT_Z + 0.1), PLANK_D)
    g.clear((-0.07, 0.0, POT_Z - 0.11), (0.07, POT_Y - 0.05, POT_Z + 0.11))
    return worn(g, 1)


def bed():
    """The round stone bed with its raised rim, a hole for the spindle, and a lipped
    spout on its south side (model +z), stained with oil below the lip."""
    g = Grid(V)
    _disc_y(g, BED_Y0, BED_Y1, BED_R, BED, BED_D)
    _disc_y(g, BED_Y1, BED_Y1 + RIM_H, BED_R, BED_D, None, r0=BED_R - 0.06)
    g.clear((-0.04, BED_Y1, BED_R - 0.08), (0.04, BED_Y1 + RIM_H, BED_R + 0.02))
    g.box((-0.05, BED_Y1 - 0.03, BED_R - 0.02), (0.05, BED_Y1, BED_R + 0.07), BED_D)   # spout lip
    g.box((-0.05, BED_Y1, BED_R + 0.0), (-0.035, BED_Y1 + 0.03, BED_R + 0.07), BED_D)
    g.box((0.035, BED_Y1, BED_R + 0.0), (0.05, BED_Y1 + 0.03, BED_R + 0.07), BED_D)
    for k in list(g.c):   # an oil stain down the rim under the spout
        x, y, z = ((k[i] + 0.5) * V for i in range(3))
        if z > BED_R - 0.1 and abs(x) < 0.07 and y < BED_Y1 + 0.02:
            g.c[k] = tuple(int(ch * 0.78) for ch in g.c[k])
    return worn(g, 2, low=0.0, chance=0.1)


def crown_wheel():
    """The crown wheel lying flat on the spindle under the bed: it turns with the arm."""
    g = Grid(V)
    yc = SHAFT_Y + 0.08
    _disc_y(g, yc, yc + 0.035, 0.22, PLANK, PLANK_D)
    for n in range(12):
        a = n * math.tau / 12
        x, z = 0.185 * math.cos(a), 0.185 * math.sin(a)
        g.box((x - 0.015, yc - 0.06, z - 0.015), (x + 0.015, yc, z + 0.015), POST)
    return g


def shaft():
    """The level drive shaft right across the block at the drive's height, out to both
    edges, with the lantern pinion on it that the crown wheel's cogs mesh with; about
    its own axis (y = z = 0)."""
    g = Grid(V)
    g.box((-0.5, -0.035, -0.035), (0.5, 0.035, 0.035), AXLE)
    for x in (0.14, 0.24):
        _disc_x(g, x, x + 0.025, 0.07, PLANK_D)
    for n in range(8):
        a = n * math.tau / 8
        g.box((0.16, 0.055 * math.cos(a) - 0.01, 0.055 * math.sin(a) - 0.01), (0.24, 0.055 * math.cos(a) + 0.01, 0.055 * math.sin(a) + 0.01), POST)
    return g


def arm():
    """The upright spindle with its crown wheel, its arm through the runner stone and
    the sweep trailing behind it; about the spindle (x = z = 0), turned about +y."""
    g = Grid(V)
    g.box((-0.035, 0.12, -0.035), (0.035, SPIN_TOP, 0.035), AXLE)
    g.box((-0.06, SPIN_TOP - 0.06, -0.06), (0.06, SPIN_TOP, 0.06), PLANK_D)   # cap
    for k, c in crown_wheel().c.items():
        g.c[k] = c
    hub_y = BED_Y1 + RUN_R
    g.rod((0.0, hub_y, 0.0), (RUN_AT + RUN_W, hub_y, 0.0), 0.025, AXLE)
    st = Grid(V)
    _disc_x(st, -RUN_W * 0.5, RUN_W * 0.5, RUN_R, GRANITE, GRANITE_D)
    _disc_x(st, -RUN_W * 0.5 - 0.02, RUN_W * 0.5 + 0.02, 0.045, PLANK_D)
    for k, c in st.c.items():
        g.put_pt(((k[0] + 0.5) * V + RUN_AT, (k[1] + 0.5) * V + hub_y, (k[2] + 0.5) * V), c)
    b = math.radians(150)
    cb, sb = math.cos(b), math.sin(b)
    g.rod((0.0, BED_Y1 + 0.16, 0.0), (cb * 0.33, BED_Y1 + 0.16, sb * 0.33), 0.018, POST)
    for s in range(8):
        r = 0.11 + s * 0.03
        g.box((cb * r - 0.012, BED_Y1 + 0.005, sb * r - 0.012), (cb * r + 0.012, BED_Y1 + 0.15, sb * r + 0.012), PLANK)
    return worn(g, 3, low=0.0, chance=0.08)


def hopper():
    """A small hopper on the frame's west side (model -x), split down the middle: clay
    one side, grog the other, each with its own chute onto the bed."""
    g = Grid(V)
    x0, x1, y0, y1 = -0.5, -0.26, BED_Y1 + 0.18, BED_Y1 + 0.4
    for z0, z1 in ((-0.2, 0.0), (0.0, 0.2)):
        g.box((x0, y0, z0), (x1, y1, z0 + 0.02), PLANK_D)
        g.box((x0, y0, z1 - 0.02), (x1, y1, z1), PLANK_D)
        g.box((x0, y0, z0), (x0 + 0.02, y1, z1), PLANK_D)
        g.box((x1 - 0.02, y0, z0), (x1, y1, z1), PLANK_D)
        g.box((x0, y0, z0), (x1, y0 + 0.02, z1), PLANK_D)
    for z in (-0.1, 0.1):   # two little chutes, sloping down onto the bed
        g.rod((x1 - 0.02, y0 + 0.02, z), (-0.2, BED_Y1 + 0.08, z * 0.6), 0.025, PLANK)
    for z in (-0.18, 0.15):   # posts down to the frame
        g.box((x0 + 0.02, BED_Y0, z), (x0 + 0.05, y0, z + 0.03), POST)
    return worn(g, 4, low=0.0)


def catch_pot():
    """The fired clay pot standing under the spout (its own catch pot)."""
    g = Grid(V)
    y = POT_Y
    _disc_y(g, y, y + 0.02, POT_R - 0.015, POT_D)
    _disc_y(g, y + 0.02, y + 0.2, POT_R, POT, None, r0=POT_R - 0.022)
    _disc_y(g, y + 0.2, y + 0.23, POT_R - 0.012, POT_D, None, r0=POT_R - 0.03)
    return worn(g, 5, low=0.0, chance=0.1)


def pot_oil():
    """Oil standing in the catch pot (drawn while it holds some)."""
    g = Grid(V)
    _disc_y(g, POT_Y + 0.12, POT_Y + 0.15, POT_R - 0.022, OIL)
    return g


def body():
    """Everything that stands still, the catch pot moved under the spout."""
    g = merge_cells([(frame(), (0, 0, 0)), (bed(), (0, 0, 0)), (hopper(), (0, 0, 0)), (catch_pot(), (0.0, 0.0, POT_Z))])
    return g


def bed_load(kind):
    """What lies on the bed while it works: a ring of stuff round the stone's track,
    and a little of the clay and grog in the hopper while it mixes."""
    g = Grid(V)
    col = {"bark": BARK, "clay": CLAY, "seed": SEED}[kind]
    n = int(BED_R / V) + 1
    for i in range(-n, n):
        for k in range(-n, n):
            x, z = (i + 0.5) * V, (k + 0.5) * V
            d = math.hypot(x, z)
            if 0.09 < d < BED_R - 0.07 and ((i * 7 + k * 13) % 5) < 3:
                g.put_pt((x, BED_Y1 + 0.01, z), GROG if kind == "clay" and ((i + k) % 3) == 0 else col)
    if kind == "clay":
        y1 = BED_Y1 + 0.4
        g.box((-0.48, y1 - 0.08, -0.18), (-0.28, y1 - 0.02, -0.02), CLAY)
        g.box((-0.48, y1 - 0.08, 0.02), (-0.28, y1 - 0.02, 0.18), GROG)
    return g


def whole(load=None, oil=False, turn=0.6):
    """The whole machine as it stands (for the preview, the icon and the ground model)."""
    ca, sa = math.cos(turn), math.sin(turn)
    a = arm()
    turned = Grid(V)
    for k, c in a.c.items():
        x, y, z = ((k[i] + 0.5) * V for i in range(3))
        turned.put_pt((x * ca - z * sa, y, x * sa + z * ca), c)
    parts = [(body(), (0, 0, 0)), (turned, (0, 0, 0)), (shaft(), (0, SHAFT_Y, 0))]
    if load:
        parts.append((bed_load(load), (0, 0, 0)))
    if oil:
        parts.append((pot_oil(), (0.0, 0.0, POT_Z)))
    return merge_cells(parts)


def crushed_pile():
    """A heap of crushed oak bark: coarse brown chips and fibres, darker inside."""
    g = Grid(0.02)
    for i in range(-6, 7):
        for k in range(-6, 7):
            d = math.hypot(i, k)
            h = int(round(4.5 - d * 0.75 + (_h((i, 0, k), 9) - 0.5) * 1.5))
            for j in range(max(0, h)):
                col = BARK if _h((i, j, k), 11) > 0.25 else [(78, 54, 36)]
                if j == h - 1 and _h((i, j, k), 13) < 0.3:
                    col = [(132, 98, 66)]   # the paler inner bark showing
                g.put_pt(((i + 0.5) * 0.02, (j + 0.5) * 0.02, (k + 0.5) * 0.02), col)
    return g


def floor_slab(x0, x1, z0, z1):
    g = Grid(V)
    g.box((x0, -0.05, z0), (x1, 0.0, z1), FLOOR)
    return g


def preview(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (1800, 1320), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)

    def put(parts, at, size, label, yaw=35, pitch=24):
        im = voxel_icons.render(centred(merge_cells(parts)), size=size, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
        sheet.alpha_composite(im, at)
        dr.text((at[0] + 10, at[1] - 16), label, fill=(40, 32, 24, 255))

    drive = [(scaled(shaft_rod(), 1.0, V), (1.0, SHAFT_Y, 0)), (bearings(Grid(V)), (1.0, 0, 0))]
    put([(whole("bark"), (0, 0, 0))] + drive, (20, 40), 600, "Edge runner (copper): granite stone rolling round its bed, driven from a level shaft", yaw=35, pitch=24)
    put([(whole("clay", turn=2.4), (0, 0, 0))], (640, 40), 540, "Mixing clay and grog from its two-sided hopper", yaw=-50, pitch=30)
    put([(whole("seed", oil=True, turn=4.0), (0, 0, 0))], (1200, 40), 560, "Pressing linseed: oil runs from the spout into the catch pot", yaw=15, pitch=16)
    person = scaled(walker(), 1.0, V)
    put([(whole("bark"), (0, 0, 0)), (person, (-0.2, 0.0, 1.0)), (floor_slab(-0.9, 1.0, -0.8, 1.4), (0, 0, 0))],
        (20, 680), 600, "Beside a person, for scale", yaw=50, pitch=18)
    put([(frame(), (0, 0, 0)), (arm(), (0, 0, 0)), (shaft(), (0, SHAFT_Y, 0))], (660, 680), 520, "Under the bed: crown wheel and lantern from the drive shaft", yaw=30, pitch=10)
    pi = voxel_icons.render(centred(crushed_pile()), lay=False).resize((160, 160), Image.NEAREST)
    sheet.alpha_composite(pi, (1560, 820))
    dr.text((1560, 784), "Crushed bark (icon)", fill=(40, 32, 24, 255))
    im = voxel_icons.render(centred(scaled(whole(), 0.5, 0.03)), lay=False)
    im = im.resize((192, 192), Image.NEAREST)
    sheet.alpha_composite(im, (1300, 800))
    dr.text((1310, 784), "Edge runner (icon)", fill=(40, 32, 24, 255))
    path = os.path.join(out_dir, "edge_runner_v2.png")
    sheet.save(path)
    print("preview", path)


def main():
    from mill_art import part_entry, toned
    parts = {"edge.frame": body(), "edge.arm": arm(), "edge.shaft": shaft(), "edge.oil": pot_oil()}
    for kind in ("bark", "seed", "clay"):
        parts["edge.load." + kind] = bed_load(kind)
    models = {"_about": "Placed models of automation step 3's edge runner mill (Machines kind edge_runner, EdgeRunners), merged into power_models.json's parts by DriveViews; cells in voxel_icons' format, each part about its pivot. Made by tools/items/edge_runner_art.py; regenerate, don't hand-edit."}
    for k, g in parts.items():
        models[k] = part_entry(g)
    models["_pivots"] = {"edge.arm": [0, 0, 0], "edge.shaft": [0, SHAFT_Y, 0], "edge.oil": [0, 0, POT_Z]}
    write_lines("assets/models/power_models_edge_runner.json", models)
    for k, g in parts.items():
        print("part", k, len(g.c), "cells")
    kit = centred(scaled(whole(), 0.5, 0.03))
    ground = {"_about": "Cell model of the edge runner lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/edge_runner_art.py; regenerate, don't hand-edit."}
    ground["edge_runner"] = {"v": kit["v"], "o": [round(x, 4) for x in kit["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in kit["c"]], "src": "tools/items/edge_runner_art.py"}
    pile = centred(crushed_pile())
    ground["crushed_bark"] = {"v": pile["v"], "o": [round(x, 4) for x in pile["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in pile["c"]], "src": "tools/items/edge_runner_art.py"}
    write_lines("assets/models/voxel_items_edge_runner.json", ground)
    voxel_icons.render(kit, lay=False).save("assets/textures/items/edge_runner.png")
    voxel_icons.render(pile, lay=False).save("assets/textures/items/crushed_bark.png")
    print("icon edge_runner", len(kit["c"]), "cells; crushed_bark", len(pile["c"]))


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        main()
