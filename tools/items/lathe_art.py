"""Voxel art for automation slice 5's lathes (Block, questions 100807, 101906 and 101912;
docs/roadmap/automation.md): the pole lathe (copper), a bench of two rails on four legs
with a head and a tail poppet; a cord from a springy pole overhead wraps once round the
work and runs down to a foot treadle, so the work turns towards the turner on the down
stroke and back on the pole's return. The powered lathe (bronze), a heavier bed whose
spindle is belted up from the level drive shaft under it; a slide rest holds a chisel to
the work, a sloping rack behind feeds blanks down between the centres and the turned
pieces roll out into a tray in front.
Worn as Block chose for made things (2026-12-29, "B: used").

Run from the repo root:
  PYTHONPATH=tools/items python3 -B tools/items/lathe_art.py --preview DIR   a preview sheet
"""
import math
import os
import sys

from PIL import Image, ImageDraw

import voxel_icons  # noqa: E402
from mill_art import Grid, PLANK, PLANK_D, POST, AXLE, merge_cells, centred  # noqa: E402
from power_art import SHAFT_Y, scaled  # noqa: E402
from drive_parts_art import _disc_x, walker, write_lines  # noqa: E402
from edge_runner_art import worn, floor_slab  # noqa: E402

V = 0.025
WORK = [(196, 164, 112), (188, 156, 104), (202, 170, 118)]      # fresh-turned wood
BARK = [(110, 82, 56), (102, 76, 52)]
CORD = [(170, 150, 108), (160, 140, 100)]
SPRING = [(122, 98, 64), (114, 90, 60)]
COPPER = [(184, 115, 64), (172, 106, 58)]
BRONZE = [(184, 146, 76), (176, 138, 70), (192, 154, 82)]
BRONZE_D = [(136, 104, 52)]
LEATHER = [(112, 72, 44), (104, 66, 40)]
IRONISH = [(70, 64, 60)]

BED_Y = 0.92       # the pole lathe's bed top
WORK_Y = 1.12      # its centres
P_BED_Y = 0.97     # the powered lathe's bed top
P_WORK_Y = 1.17    # its centres


def _ring_x(g, x0, x1, r, col, yc, zc=0.0, r0=0.0):
    m = Grid(g.v)
    _disc_x(m, x0, x1, r, col, r0=r0)
    oy, oz = int(round(yc / g.v)), int(round(zc / g.v))
    for (i, j, k), c in m.c.items():
        g.c[(i, j + oy, k + oz)] = c


# --- the pole lathe ------------------------------------------------------------------
# Two blocks long along x (a pole fits between its centres), its middle at x = 0.

P_HALF = 0.95       # half the bed's length
HEAD_X = -0.54      # the head poppet's centre point
TAIL_X = 0.52       # the tail poppet's
CORD_X = -0.05      # where the cord runs down to the treadle
HINGE = (CORD_X, 0.03, -0.3)    # the treadle's hinge peg at the back
POLE_AT = (0.89, 1.92, -0.28)   # where the spring pole is clamped to its post
POLE_TIP = (CORD_X, 2.2, 0.0)


def pole_frame():
    g = Grid(V)
    for x in (-0.88, 0.80):
        for z in (-0.2, 0.14):
            g.box((x, 0.0, z), (x + 0.07, BED_Y - 0.1, z + 0.07), POST)
        g.box((x, 0.18, -0.2), (x + 0.07, 0.24, 0.21), PLANK_D)              # stretcher
    for z in (-0.075, 0.035):
        g.box((-P_HALF, BED_Y - 0.1, z), (P_HALF, BED_Y, z + 0.04), PLANK)   # the two rails
    # head and tail poppets, wedged through the gap between the rails
    for x0, x1 in ((HEAD_X - 0.08, HEAD_X), (TAIL_X, TAIL_X + 0.08)):
        g.box((x0, BED_Y, -0.06), (x1, WORK_Y + 0.11, 0.06), PLANK_D)
        g.box((x0 + 0.02, BED_Y - 0.18, -0.03), (x1 - 0.02, BED_Y - 0.1, 0.03), PLANK_D)
        g.box((x0 - 0.01, BED_Y - 0.17, -0.06), (x1 + 0.01, BED_Y - 0.13, 0.06), PLANK)  # wedge
    g.rod((HEAD_X, WORK_Y, 0.0), (HEAD_X + 0.03, WORK_Y, 0.0), 0.012, COPPER)    # copper centres
    g.rod((TAIL_X - 0.03, WORK_Y, 0.0), (TAIL_X, WORK_Y, 0.0), 0.012, COPPER)
    # the tool rest on its two arms
    g.box((-0.48, WORK_Y - 0.08, 0.085), (0.44, WORK_Y - 0.05, 0.115), PLANK)
    for x in (-0.4, 0.34):
        g.box((x, BED_Y, 0.075), (x + 0.04, WORK_Y - 0.08, 0.115), PLANK_D)
    # the spring pole's post and brace at the back of the tail end
    g.box((0.85, 0.0, -0.32), (0.93, 2.0, -0.24), POST)
    g.rod((0.89, 0.95, -0.28), (0.89, 0.55, -0.05), 0.02, POST)
    g.box((0.84, 1.86, -0.33), (0.94, 1.97, -0.23), CORD)                    # the pole's lashing
    # the treadle's hinge peg; the cord from the pole's tip down to the treadle
    g.box((CORD_X - 0.08, 0.0, -0.34), (CORD_X + 0.08, 0.05, -0.28), PLANK_D)
    g.rod((CORD_X, WORK_Y + 0.07, -0.005), (CORD_X, 2.17, 0.0), 0.006, CORD)
    g.rod((CORD_X, WORK_Y - 0.07, 0.005), (CORD_X, 0.16, 0.0), 0.006, CORD)
    _ring_x(g, CORD_X - 0.01, CORD_X + 0.01, 0.075, CORD, WORK_Y, r0=0.06)   # the cord's turn round the work
    return worn(g, salt=5)


def spring_pole():
    """The springy sapling clamped to the post, its tip over the work."""
    g = Grid(V)
    a, b = POLE_AT, POLE_TIP
    n = 30
    for s in range(n):
        t0, t1 = s / n, (s + 1) / n
        p = [a[i] + (b[i] - a[i]) * t0 for i in range(3)]
        q = [a[i] + (b[i] - a[i]) * t1 for i in range(3)]
        g.rod(p, q, 0.05 - 0.025 * t0, SPRING)
    return g


def treadle():
    """The foot treadle, hinged at the back, its foot end raised at the front."""
    g = Grid(V)
    n = 40
    for s in range(n + 1):
        t = s / n
        z = -0.3 + 0.72 * t
        y = 0.04 + 0.2 * t
        g.box((CORD_X - 0.06, y, z), (CORD_X + 0.06, y + 0.03, z + 0.03), PLANK)
    return worn(g, salt=6)


def pole_work(kind="bowl", turned=0.5):
    """Work between the centres, for the preview only (in the game the workpiece draws itself)."""
    g = Grid(V)
    if kind == "bowl":
        g.rod((HEAD_X, WORK_Y, 0.0), (-0.12, WORK_Y, 0.0), 0.03, WORK)       # mandrel
        _ring_x(g, -0.14, 0.12, 0.11, BARK, WORK_Y)
        _ring_x(g, -0.14, 0.12 - 0.2 * turned, 0.105, WORK, WORK_Y)
        g.c = {k: c for k, c in g.c.items() if not (k[0] * V > 0.06 - 0.08 * turned and math.hypot((k[1] + 0.5) * V - WORK_Y, (k[2] + 0.5) * V) < 0.075)}
        g.rod((0.12, WORK_Y, 0.0), (TAIL_X, WORK_Y, 0.0), 0.012, WORK)
    else:
        cut = HEAD_X + (TAIL_X - HEAD_X) * turned
        _ring_x(g, HEAD_X, cut, 0.03, WORK, WORK_Y)
        _ring_x(g, cut, TAIL_X, 0.045, BARK, WORK_Y)
    return g


def chisel(at, to):
    g = Grid(V)
    g.rod(at, [(at[i] + to[i]) / 2 for i in range(3)], 0.016, POST)
    g.rod([(at[i] + to[i]) / 2 for i in range(3)], to, 0.008, COPPER)
    return g


def pole_lathe(kind="bowl", turned=0.5, work=True):
    out = [(pole_frame(), (0, 0, 0)), (spring_pole(), (0, 0, 0)), (treadle(), (0, 0, 0))]
    if work:
        out += [(pole_work(kind, turned), (0, 0, 0)), (chisel((0.0, WORK_Y, 0.32), (0.0, WORK_Y - 0.01, 0.12)), (0, 0, 0))]
    return out


# --- the powered lathe ---------------------------------------------------------------

def power_frame():
    g = Grid(V)
    for x in (-0.36, 0.34):
        for z in (-0.22, 0.14):
            g.box((x, 0.0, z), (x + 0.08, P_BED_Y - 0.12, z + 0.08), POST)
        g.box((x, P_BED_Y - 0.2, -0.22), (x + 0.08, P_BED_Y - 0.12, 0.22), PLANK_D)
        g.box((x - 0.01, SHAFT_Y - 0.07, -0.06), (x + 0.09, SHAFT_Y + 0.07, 0.06), BRONZE_D)  # bearings
    for z in (-0.09, 0.03):
        g.box((-0.44, P_BED_Y - 0.12, z), (0.50, P_BED_Y, z + 0.06), PLANK)
    # headstock: a block with bronze caps over the spindle
    g.box((-0.40, P_BED_Y, -0.09), (-0.26, P_WORK_Y + 0.08, 0.09), PLANK_D)
    g.box((-0.41, P_WORK_Y - 0.03, -0.05), (-0.25, P_WORK_Y + 0.04, 0.05), BRONZE)
    # tailstock with a bronze screw wheel
    g.box((0.24, P_BED_Y, -0.08), (0.36, P_WORK_Y + 0.07, 0.08), PLANK_D)
    g.rod((0.36, P_WORK_Y, 0.0), (0.42, P_WORK_Y, 0.0), 0.01, BRONZE_D)
    _ring_x(g, 0.42, 0.44, 0.06, BRONZE, P_WORK_Y, r0=0.035)
    g.rod((0.20, P_WORK_Y, 0.0), (0.24, P_WORK_Y, 0.0), 0.012, BRONZE)
    # slide rest on a guide along the front of the bed
    g.box((-0.26, P_BED_Y, 0.15), (0.22, P_BED_Y + 0.03, 0.2), PLANK_D)
    # hopper rack behind: two sloping side boards, a stop at its foot
    for x in (-0.24, 0.20):
        n = 30
        for s in range(n + 1):
            t = s / n
            z = -0.47 + 0.34 * t
            y = 1.52 - 0.28 * t
            g.box((x, y - 0.1, z), (x + 0.04, y + 0.04, z + 0.02), PLANK)
        g.box((x, P_BED_Y, -0.47), (x + 0.04, 1.42, -0.43), POST)
    g.box((-0.24, 1.12, -0.15), (0.24, 1.26, -0.12), PLANK_D)
    # the tray the turned pieces roll into
    g.box((-0.3, 0.52, 0.24), (0.3, 0.56, 0.48), PLANK)
    for x in (-0.3, 0.27):
        g.box((x, 0.56, 0.24), (x + 0.03, 0.66, 0.48), PLANK_D)
    g.box((-0.3, 0.56, 0.45), (0.3, 0.66, 0.48), PLANK_D)
    g.box((-0.3, 0.0, 0.28), (-0.26, 0.52, 0.32), POST)
    g.box((0.26, 0.0, 0.28), (0.3, 0.52, 0.32), POST)
    return worn(g, salt=9)


CARRIAGE_X = 0.0     # where the slide rest's carriage is drawn on its guide


def power_belt():
    """The leather belt from the shaft's pulley up to the spindle's (part of the frame)."""
    g = Grid(V)
    for zs in (-1, 1):
        g.box((-0.48, SHAFT_Y, zs * 0.115 - 0.006), (-0.44, P_WORK_Y, zs * 0.115 + 0.006), LEATHER)
    return g


def power_shaft():
    """The level drive shaft under the bed and its pulley, turning about (0, SHAFT_Y, 0)."""
    g = Grid(V)
    g.rod((-0.5, SHAFT_Y, 0.0), (0.5, SHAFT_Y, 0.0), 0.045, AXLE)
    _ring_x(g, -0.49, -0.43, 0.12, PLANK_D, SHAFT_Y)
    for k in range(4):   # spokes drawn darker so its turning shows
        ang = k * math.pi / 2
        g.box((-0.495, SHAFT_Y + math.sin(ang) * 0.06 - 0.01, math.cos(ang) * 0.06 - 0.01), (-0.425, SHAFT_Y + math.sin(ang) * 0.06 + 0.01, math.cos(ang) * 0.06 + 0.01), POST)
    return g


def power_spindle():
    """The spindle in the headstock and its pulley, turning about (0, P_WORK_Y, 0)."""
    g = Grid(V)
    g.rod((-0.48, P_WORK_Y, 0.0), (-0.20, P_WORK_Y, 0.0), 0.022, IRONISH)
    _ring_x(g, -0.49, -0.43, 0.10, PLANK, P_WORK_Y)
    _ring_x(g, -0.495, -0.425, 0.035, BRONZE, P_WORK_Y)
    g.box((-0.495, P_WORK_Y + 0.05, -0.012), (-0.425, P_WORK_Y + 0.09, 0.012), POST)
    g.box((-0.205, P_WORK_Y - 0.04, -0.01), (-0.195, P_WORK_Y + 0.04, 0.01), BRONZE_D)   # the drive spur
    return g


def power_work(turned=0.5):
    """A blank between the centres, half turned, turning with the spindle."""
    g = Grid(V)
    cut = -0.2 + 0.4 * turned
    _ring_x(g, -0.2, cut, 0.032, WORK, P_WORK_Y)
    _ring_x(g, cut, 0.2, 0.05, BARK, P_WORK_Y)
    g.box((cut - 0.02, P_WORK_Y + 0.03, -0.01), (cut + 0.02, P_WORK_Y + 0.05, 0.01), BARK)   # a knot, so its turning shows
    return g


def power_carriage():
    """The slide rest's carriage on its guide and its bronze clamp; slides along the work while it turns."""
    g = Grid(V)
    x = CARRIAGE_X
    g.box((x - 0.05, P_BED_Y + 0.03, 0.08), (x + 0.05, P_BED_Y + 0.12, 0.21), PLANK)
    g.box((x - 0.03, P_BED_Y + 0.12, 0.1), (x + 0.03, P_BED_Y + 0.16, 0.19), BRONZE)
    g.rod((x + 0.05, P_BED_Y + 0.08, 0.21), (x + 0.05, P_BED_Y + 0.2, 0.3), 0.01, POST)   # feed lever
    return worn(g, salt=11)


def power_chisel():
    """The chisel clamped in the slide rest, shown while one is fitted."""
    g = Grid(V)
    x = CARRIAGE_X
    g.rod((x, P_WORK_Y - 0.01, 0.2), (x, P_WORK_Y - 0.01, 0.075), 0.01, BRONZE_D)
    g.rod((x, P_WORK_Y - 0.01, 0.08), (x, P_WORK_Y - 0.01, 0.055), 0.007, BRONZE)
    return g


def power_blanks():
    """Blanks waiting in the rack behind, shown while it holds some."""
    g = Grid(V)
    for t in (0.15, 0.45, 0.75):
        z = -0.47 + 0.34 * t + 0.03
        y = 1.52 - 0.28 * t + 0.08
        _ring_x(g, -0.2, 0.2, 0.045, BARK, y, z)
    return g


def power_made():
    """Turned pieces in the tray in front, shown while it holds some."""
    g = Grid(V)
    g.rod((-0.22, 0.6, 0.3), (0.2, 0.6, 0.34), 0.03, WORK)
    g.rod((-0.2, 0.6, 0.4), (0.15, 0.6, 0.38), 0.025, WORK)
    return g


def power_lathe(turned=0.6, full=True):
    out = [(power_frame(), (0, 0, 0)), (power_belt(), (0, 0, 0)), (power_carriage(), (0, 0, 0)), (power_shaft(), (0, 0, 0)), (power_spindle(), (0, 0, 0))]
    if full:
        out += [(power_work(turned), (0, 0, 0)), (power_chisel(), (0, 0, 0)), (power_blanks(), (0, 0, 0)), (power_made(), (0, 0, 0))]
    return out


# --- preview -------------------------------------------------------------------------

def preview(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (1800, 1320), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)

    def put(parts, at, size, label, yaw=35, pitch=24):
        im = voxel_icons.render(centred(merge_cells(parts)), size=size, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
        sheet.alpha_composite(im, at)
        dr.text((at[0] + 10, at[1] - 16), label, fill=(40, 32, 24, 255))

    put(pole_lathe("bowl", 0.5), (20, 40), 600, "Pole lathe (copper): turning a bowl; the cord runs from the spring pole round the work to the treadle", yaw=30, pitch=20)
    put(pole_lathe("haft", 0.6), (640, 40), 540, "Pole lathe turning a haft, from the turner's side", yaw=-25, pitch=18)
    person = scaled(walker(), 1.0, V)
    put(pole_lathe("haft", 0.3) + [(person, (-0.05, 0.12, 0.62)), (floor_slab(-0.6, 0.6, -0.6, 1.0), (0, 0, 0))],
        (1200, 40), 560, "Beside a person, one foot on the treadle", yaw=55, pitch=16)
    put(power_lathe(0.6), (20, 680), 600, "Powered lathe (bronze): belted from the drive shaft, fed from the rack behind", yaw=35, pitch=22)
    put(power_lathe(0.3), (640, 680), 540, "From the front: slide rest with its chisel, tray for turned pieces", yaw=-30, pitch=14)
    put(power_lathe(0.85) + [(person, (0.0, 0.0, 0.85)), (floor_slab(-0.6, 0.6, -0.6, 1.2), (0, 0, 0))],
        (1200, 680), 560, "Beside a person, for scale", yaw=60, pitch=16)
    path = os.path.join(out_dir, "lathe_v2.png")
    sheet.save(path)
    print("preview", path)


def main():
    from mill_art import part_entry, toned
    frame = merge_cells([(power_frame(), (0, 0, 0)), (power_belt(), (0, 0, 0))])
    parts = {"plathe.frame": pole_frame(), "plathe.pole": spring_pole(), "plathe.treadle": treadle(),
             "lathe.frame": frame, "lathe.carriage": power_carriage(), "lathe.shaft": power_shaft(), "lathe.spindle": power_spindle(), "lathe.work": power_work(),
             "lathe.chisel": power_chisel(), "lathe.blanks": power_blanks(), "lathe.made": power_made()}
    pivots = {"plathe.pole": list(POLE_AT), "plathe.treadle": list(HINGE), "lathe.shaft": [0, SHAFT_Y, 0],
              "lathe.spindle": [0, P_WORK_Y, 0], "lathe.work": [0, P_WORK_Y, 0]}
    models = {"_about": "Placed models of automation slice 5's lathes: the pole lathe (plathe.*, PoleLathes, drawn by PoleLatheViews) and the powered lathe (lathe.*, Machines kind lathe, Lathes, drawn by DriveViews); merged into power_models.json's parts by DriveViews; cells in voxel_icons' format, each part about its pivot. Made by tools/items/lathe_art.py; regenerate, don't hand-edit."}
    for k, g in parts.items():
        models[k] = part_entry(g, tuple(pivots.get(k, (0.0, 0.0, 0.0))))
    models["_pivots"] = pivots
    write_lines("assets/models/power_models_lathe.json", models)
    for k, g in parts.items():
        print("part", k, len(g.c), "cells")
    ground = {"_about": "Cell models of the pole lathe and the powered lathe lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/lathe_art.py; regenerate, don't hand-edit."}
    for item, model, f in (("pole_lathe", pole_lathe(work=False), 0.3), ("power_lathe", power_lathe(full=False), 0.5)):
        kit = centred(scaled(merge_cells(model), f, 0.03))
        ground[item] = {"v": kit["v"], "o": [round(x, 4) for x in kit["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in kit["c"]], "src": "tools/items/lathe_art.py"}
        voxel_icons.render(kit, lay=False).save("assets/textures/items/%s.png" % item)
        print("icon", item, len(kit["c"]), "cells")
    write_lines("assets/models/voxel_items_lathe.json", ground)


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        main()
