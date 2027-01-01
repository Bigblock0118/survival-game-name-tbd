"""Voxel art for automation slice 7's water lifter, a noria (Block, questions 100807, 101906,
101907 and 101914; docs/roadmap/automation.md, docs/design/noria.md): bronze. A wheel of clay
pots stands in a channel or stream between its banks, turned from a level drive shaft coupled
to its axle. The pots dip and fill at the bottom, rise full on one side, and tip over the top
into a trough that carries the water sideways, out over the bank, to a spout over a channel dug
in the higher ground two blocks above the water it lifts from.
Block chose "Build it as planned" on the card of 2027-01-01 (spec and preview noria_v1.png).
Worn as Block chose for made things (2026-12-29, "B: used").
Model frame: the axle along x, the spout toward +x, the drive shaft joins at -x; y 0 is the banks' top.

Run from the repo root:
  PYTHONPATH=tools/items python3 -B tools/items/noria_art.py               models and icons
  PYTHONPATH=tools/items python3 -B tools/items/noria_art.py --preview DIR   a preview sheet
"""
import math
import os
import sys

from PIL import Image, ImageDraw

import voxel_icons  # noqa: E402
from mill_art import Grid, PLANK, PLANK_D, POST, AXLE, STONE, STONE_D, merge_cells, centred  # noqa: E402
from drive_parts_art import walker, write_lines  # noqa: E402
from power_art import scaled  # noqa: E402
from edge_runner_art import worn  # noqa: E402

V = 0.04
WATER = [(78, 104, 112), (72, 98, 106), (84, 110, 118)]
WATER_T = [(96, 126, 134), (90, 120, 128)]
CLAY = [(172, 108, 72), (162, 100, 66), (180, 116, 78)]
CLAY_D = [(132, 80, 52)]
BRONZE = [(184, 146, 76), (176, 138, 70), (192, 154, 82)]
EARTH = [(118, 96, 66), (110, 90, 62), (124, 102, 70)]
GRASS = [(112, 124, 74), (104, 118, 70), (118, 130, 78)]

AX_Y = 0.5        # the axle, level with a drive shaft on the bank
R = 1.7           # to the rim
SURF = -1.0       # the water it lifts from (a block under the bank top)
TOP_SURF = 0.95   # the upper channel's water, two blocks higher
RIM_X = 0.22
TROUGH_Y = 1.86


def _ring(g, x, r0, r1, col, n=72):
    for s in range(n):
        a0, a1 = s / n * math.tau, (s + 1) / n * math.tau
        for r in (r0, r1):
            g.rod((x, AX_Y + r * math.sin(a0), r * math.cos(a0)), (x, AX_Y + r * math.sin(a1), r * math.cos(a1)), V * 0.6, col)


def wheel(full_side=1.0, wet=True):
    g = Grid(V)
    for x in (-RIM_X, RIM_X):
        _ring(g, x, R - 0.16, R - 0.04, PLANK)
        for k in range(8):   # spokes
            a = k / 8 * math.tau + 0.2
            g.rod((x, AX_Y, 0.0), (x, AX_Y + (R - 0.1) * math.sin(a), (R - 0.1) * math.cos(a)), 0.035, POST)
    g.box((-RIM_X - 0.06, AX_Y - 0.12, -0.12), (RIM_X + 0.06, AX_Y + 0.12, 0.12), PLANK_D)   # hub
    n = 12
    for k in range(n):   # cross bars and the pots tied on between the rims
        a = k / n * math.tau
        y, z = AX_Y + (R - 0.1) * math.sin(a), (R - 0.1) * math.cos(a)
        g.rod((-RIM_X, y, z), (RIM_X, y, z), 0.025, PLANK_D)
        py, pz = AX_Y + (R + 0.03) * math.sin(a + 0.1), (R + 0.03) * math.cos(a + 0.1)
        g.box((-0.15, py - 0.1, pz - 0.1), (0.15, py + 0.1, pz + 0.1), CLAY)
        g.box((-0.16, py - 0.04, pz - 0.04), (0.16, py + 0.04, pz + 0.04), CLAY_D)
        rising = math.cos(a) * full_side > 0.15 and -1.2 < math.sin(a) < 0.95
        if wet and rising:   # full pots on the rising side show water at their mouths
            g.box((-0.12, py + 0.06, pz - 0.07), (0.12, py + 0.1, pz + 0.07), WATER_T)
    return worn(g, salt=31)


def frame():
    g = Grid(V)
    for x in (-0.78, 0.7):   # an A-frame on each bank carrying the axle
        for z in (-0.75, 0.75):
            g.rod((x + 0.04, 0.0, z), (x + 0.04, AX_Y + 0.06, 0.0), 0.045, POST)
        g.box((x, 0.0, -0.85), (x + 0.08, 0.08, 0.85), PLANK_D)       # sill on the bank
        g.box((x - 0.02, AX_Y - 0.1, -0.12), (x + 0.1, AX_Y + 0.12, 0.12), BRONZE)   # bearing
    g.rod((-0.9, AX_Y, 0.0), (0.82, AX_Y, 0.0), 0.06, AXLE)          # the axle across the channel
    g.box((-1.0, AX_Y - 0.12, -0.12), (-0.9, AX_Y + 0.12, 0.12), BRONZE)   # coupling: the drive shaft joins here
    # the trough the pots tip into, carried out over the right bank to the spout
    g.box((-0.18, TROUGH_Y - 0.06, -0.62), (0.18, TROUGH_Y, -0.2), PLANK)        # catch box under the top
    g.box((-0.18, TROUGH_Y, -0.62), (-0.16, TROUGH_Y + 0.12, -0.2), PLANK_D)
    g.box((0.0, TROUGH_Y - 0.06, -0.52), (2.2, TROUGH_Y, -0.3), PLANK)            # the trough
    g.box((0.0, TROUGH_Y, -0.54), (2.2, TROUGH_Y + 0.1, -0.52), PLANK_D)
    g.box((0.0, TROUGH_Y, -0.3), (2.2, TROUGH_Y + 0.1, -0.28), PLANK_D)
    for x in (0.7, 1.7):   # posts under it
        g.box((x, 0.0 if x < 1.5 else TOP_SURF + 0.05, -0.46), (x + 0.07, TROUGH_Y - 0.06, -0.38), POST)
    return worn(g, salt=32)


def water():
    """Water running while it lifts: tipped into the catch box, along the trough and falling from the spout."""
    g = Grid(V)
    g.box((-0.14, TROUGH_Y, -0.58), (0.14, TROUGH_Y + 0.03, -0.24), WATER_T)
    g.box((0.02, TROUGH_Y, -0.5), (2.2, TROUGH_Y + 0.03, -0.32), WATER_T)
    g.rod((2.2, TROUGH_Y - 0.06, -0.41), (2.3, TOP_SURF + 0.02, -0.41), 0.06, WATER_T)
    return g


def site():
    """The channel the wheel stands in, its banks, and the higher ground with the upper channel."""
    g = Grid(V)
    g.box((-0.5, -2.0, -2.4), (0.5, -1.9, 2.4), STONE_D)               # bed
    g.box((-0.5, -1.9, -2.4), (0.5, SURF, 2.4), WATER)                 # the water it lifts from
    g.box((-2.2, -2.0, -2.4), (-0.5, 0.0, 2.4), EARTH)                 # left bank, the drive side
    g.box((-2.2, -0.04, -2.4), (-0.5, 0.0, 2.4), GRASS)
    g.box((0.5, -2.0, -2.4), (1.5, 0.0, 2.4), EARTH)                   # right bank
    g.box((0.5, -0.04, -2.4), (1.5, 0.0, 2.4), GRASS)
    g.box((1.5, -2.0, -2.4), (3.4, 1.0, 2.4), EARTH)                   # the higher ground
    g.box((1.5, 0.96, -2.4), (3.4, 1.0, 2.4), GRASS)
    g.clear((2.0, 0.2, -2.4), (2.6, 1.05, 1.2))                         # a channel dug along it
    g.box((2.0, 0.2, -2.4), (2.6, TOP_SURF, 1.2), WATER)                # filled from the spout
    # the drive shaft along the left bank
    g.rod((-2.2, AX_Y, 0.0), (-1.0, AX_Y, 0.0), 0.05, AXLE)
    for x in (-1.9, -1.3):
        g.box((x, 0.0, -0.06), (x + 0.07, AX_Y - 0.05, 0.06), POST)
    return g


def noria(wet=True):
    out = [(frame(), (0, 0, 0)), (wheel(wet=wet), (0, 0, 0))]
    return out + [(water(), (0, 0, 0))] if wet else out


def preview(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (1800, 1180), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)

    def put(parts, at, size, label, yaw=35, pitch=24):
        im = voxel_icons.render(centred(merge_cells(parts)), size=size, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.04)
        sheet.alpha_composite(im, at)
        dr.text((at[0] + 10, at[1] - 16), label, fill=(40, 32, 24, 255))

    person = walker()
    put(noria() + [(site(), (0, 0, 0)), (person, (-1.65, 0.0, 1.9))], (20, 40), 760,
        "Water lifter (noria, bronze): turned from a drive shaft, its clay pots lift the channel's water two blocks up", yaw=38, pitch=28)
    put(noria() + [(site(), (0, 0, 0))], (900, 40), 620, "From the far side: the higher ground and the channel the spout fills", yaw=-62, pitch=12)
    put(noria() + [(site(), (0, 0, 0))], (900, 620), 540, "The trough carries it over the bank to a spout over a dug channel", yaw=130, pitch=30)
    path = os.path.join(out_dir, "noria_v1.png")
    sheet.save(path)
    print("preview", path)


def main():
    from mill_art import part_entry, toned
    parts = {"noria.frame": (frame(), (0, 0, 0)), "noria.wheel": (wheel(wet=False), (0, AX_Y, 0)), "noria.water": (water(), (0, 0, 0))}
    models = {"_about": "Placed models of automation slice 7's water lifter (Machines kind noria, Norias, NoriaViews), merged into power_models.json's parts by DriveViews; cells in voxel_icons' format, each part about its pivot (noria.wheel turns about its axle). The axle lies along x, the spout toward +x, y 0 is the banks' top. Made by tools/items/noria_art.py; regenerate, don't hand-edit."}
    for k, (g, piv) in parts.items():
        models[k] = part_entry(g, piv)
    models["_pivots"] = {"noria.wheel": [0, AX_Y, 0]}
    write_lines("assets/models/power_models_noria.json", models)
    for k, (g, _p) in parts.items():
        print("part", k, len(g.c), "cells")
    kit = centred(scaled(merge_cells(noria(wet=False)), 0.3, 0.03))
    ground = {"_about": "Cell model of the water lifter lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/noria_art.py; regenerate, don't hand-edit."}
    ground["noria"] = {"v": kit["v"], "o": [round(x, 4) for x in kit["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in kit["c"]], "src": "tools/items/noria_art.py"}
    write_lines("assets/models/voxel_items_noria.json", ground)
    voxel_icons.render(centred(merge_cells(noria())), lay=False).save("assets/textures/items/noria.png")
    print("icon noria", len(kit["c"]), "cells on the ground")


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        main()
