"""Voxel art for automation slice 6's fulling mill (Block, questions 100807, 101906 and
101913; docs/roadmap/automation.md): one block, bronze. Two heavy wooden fulling stocks
hang from a beam over the back; tappets on the level drive shaft through the machine's
middle push each stock's tail down in turn, so its head swings up and back and falls
forward into a curved trough of water, where woven wool cloth is beaten and rolled until
it felts into thick fulled cloth. Water stands in the trough: beside a stream or channel it
runs in by itself through the spout at its front, anywhere else it is poured in.
Also the fulled wool cloth and the winter clothes it makes (coat, hood, mittens).
Block chose "Build it, water only" on the card of 2026-12-30 (spec and preview fulling_v1.png).
Worn as Block chose for made things (2026-12-29, "B: used").

Run from the repo root:
  PYTHONPATH=tools/items python3 -B tools/items/fulling_art.py               models and icons
  PYTHONPATH=tools/items python3 -B tools/items/fulling_art.py --preview DIR   a preview sheet
"""
import math
import os
import sys

from PIL import Image, ImageDraw

import voxel_icons  # noqa: E402
from mill_art import Grid, PLANK, PLANK_D, POST, AXLE, merge_cells, centred  # noqa: E402
from power_art import SHAFT_Y, scaled  # noqa: E402
from drive_parts_art import walker, write_lines  # noqa: E402
from edge_runner_art import worn, floor_slab  # noqa: E402

V = 0.025
WATER = [(78, 104, 112), (72, 98, 106), (84, 110, 118)]
WOVEN = [(196, 188, 160), (184, 176, 148), (204, 196, 168), (176, 168, 140)]   # loose plain weave
FELT = [(170, 160, 136), (166, 156, 132), (174, 164, 140)]                     # thick, even, a little darker
BRONZE = [(184, 146, 76), (176, 138, 70), (192, 154, 82)]
BRONZE_D = [(136, 104, 52)]
OAK = [(126, 98, 64), (118, 92, 60), (132, 104, 68)]   # the heavy stocks

TROUGH_Y = 0.42      # the trough's floor
TROUGH_TOP = 0.78
TROUGH_Z0, TROUGH_Z1 = 0.06, 0.46
BEAM = (1.40, 0.24)           # the pin the stocks hang from, over the trough: (y, z)
STOCK_X = (-0.2, 0.2)         # the two stocks' middles
WATER_Y = 0.66


def frame():
    g = Grid(V)
    # four corner posts, the back pair tall enough to carry the hanging beam
    for x in (-0.46, 0.40):
        g.box((x, 0.0, -0.40), (x + 0.07, SHAFT_Y + 0.2, -0.33), POST)
        g.box((x, 0.0, BEAM[1] - 0.035), (x + 0.07, BEAM[0] + 0.06, BEAM[1] + 0.035), POST)
        g.box((x, 0.0, 0.40), (x + 0.07, TROUGH_TOP, 0.47), POST)
        g.box((x, 0.2, -0.40), (x + 0.07, 0.26, 0.47), PLANK_D)              # foot rails
        g.box((x - 0.01, SHAFT_Y - 0.07, -0.06), (x + 0.08, SHAFT_Y + 0.07, 0.06), BRONZE_D)   # shaft bearings
        g.box((x, SHAFT_Y - 0.1, -0.40), (x + 0.07, SHAFT_Y - 0.06, 0.47), PLANK_D)
        g.rod((x + 0.035, BEAM[0] - 0.25, BEAM[1]), (x + 0.035, SHAFT_Y + 0.2, -0.36), 0.018, POST)   # brace
    g.box((-0.48, BEAM[0] + 0.03, BEAM[1] - 0.055), (0.49, BEAM[0] + 0.12, BEAM[1] + 0.055), PLANK_D)   # the beam the stocks hang from
    # the curved trough: a floor rising towards the back, two ends and a front wall
    n = 16
    for s in range(n):
        t = s / (n - 1)
        z = TROUGH_Z0 + (TROUGH_Z1 - TROUGH_Z0) * t
        y = TROUGH_Y + 0.16 * (1.0 - math.sin(t * math.pi * 0.5)) ** 2
        g.box((-0.38, y, z), (0.38, y + 0.05, z + 0.03), PLANK)
    g.box((-0.38, TROUGH_Y, TROUGH_Z1), (0.38, WATER_Y + 0.05, TROUGH_Z1 + 0.04), PLANK)   # a low front wall, to tip the cloth out over
    for x in (-0.42, 0.38):
        g.box((x, TROUGH_Y, TROUGH_Z0 - 0.02), (x + 0.04, TROUGH_TOP, TROUGH_Z1 + 0.04), PLANK_D)
    g.box((-0.38, TROUGH_Y - 0.04, TROUGH_Z0 - 0.02), (0.38, TROUGH_Y, TROUGH_Z1 + 0.04), PLANK_D)
    # the spout water runs in by, over the front wall at the left
    g.box((-0.36, WATER_Y + 0.05, TROUGH_Z1 + 0.04), (-0.24, WATER_Y + 0.08, 0.62), PLANK)
    for x in (-0.37, -0.24):
        g.box((x, WATER_Y + 0.05, TROUGH_Z1 + 0.04), (x + 0.01, WATER_Y + 0.12, 0.62), PLANK_D)
    return worn(g, salt=21)


def shaft():
    """The level drive shaft through the middle, with two tappets for each stock (it is lifted
    twice a turn), the second stock's a quarter turn on from the first's."""
    g = Grid(V)
    g.rod((-0.5, SHAFT_Y, 0.0), (0.5, SHAFT_Y, 0.0), 0.05, AXLE)
    for x, ang0 in zip(STOCK_X, (0.0, math.pi * 0.5)):
        for ang in (ang0, ang0 + math.pi):
            c, s = math.cos(ang), math.sin(ang)
            for d in (-0.03, 0.03):
                g.rod((x + d, SHAFT_Y, 0.0), (x + d, SHAFT_Y + s * 0.16, c * 0.16), 0.022, PLANK_D)
    return g


def _swing(g, x0, x1, piv, a, r0, r1, o0, o1, col):
    """Cells of a slab hung from `piv`, swung `a` radians back from straight down: r along it, o across (back +)."""
    d = (-math.cos(a), math.sin(a))        # along the stock, in (y, z)
    b = (-math.sin(a), -math.cos(a))       # across it, towards the back
    st = g.v * 0.5
    r = r0
    while r <= r1:
        o = o0
        while o <= o1:
            y = piv[0] + d[0] * r + b[0] * o
            z = piv[1] + d[1] * r + b[1] * o
            x = x0
            while x <= x1:
                g.put_pt((x, y, z), col)
                x += st
            o += st
        r += st


def stock(x, lift=0.0):
    """One fulling stock hung from the beam over the trough: a long arm, a tongue at its back
    that the shaft's tappet pushes up, and a heavy stepped head in the trough. `lift` 0 rests
    in the trough, 1 swung up and back (it then falls forward onto the cloth)."""
    g = Grid(V)
    a = -0.62 * lift
    _swing(g, x - 0.035, x + 0.035, BEAM, a, 0.04, 0.72, -0.03, 0.03, OAK)       # the arm
    _swing(g, x - 0.03, x + 0.03, BEAM, a, 0.56, 0.62, 0.03, 0.17, OAK)          # the tongue the tappet lifts
    _swing(g, x - 0.09, x + 0.09, BEAM, a, 0.70, 0.86, -0.06, 0.10, OAK)         # the head
    for k in range(3):                                                             # stepped teeth on its face
        _swing(g, x - 0.085, x + 0.085, BEAM, a, 0.86, 0.90 + k * 0.012, -0.10 + k * 0.035, -0.07 + k * 0.035, OAK)
    _swing(g, x - 0.095, x + 0.095, BEAM, a, 0.74, 0.77, -0.065, 0.105, BRONZE_D)  # its band
    g.box((x - 0.012, BEAM[0] - 0.03, BEAM[1] - 0.03), (x + 0.012, BEAM[0] + 0.03, BEAM[1] + 0.03), BRONZE)   # pivot pin
    return worn(g, salt=23)


def water():
    g = Grid(V)
    g.box((-0.38, WATER_Y - 0.05, TROUGH_Z0 + 0.04), (0.38, WATER_Y, TROUGH_Z1), WATER)   # only its top shows
    return g


def cloth_in(felted=False):
    """A length of cloth rolled in the trough, under the stocks."""
    g = Grid(V)
    col = FELT if felted else WOVEN
    r = 0.075 if felted else 0.065
    for x0 in (-0.34, -0.06, 0.12):
        n = 10
        for s in range(n):
            z = 0.2 + 0.05 * math.sin(s * 0.7 + x0 * 9)
            g.rod((x0 + s * 0.022, WATER_Y - 0.02, z), (x0 + s * 0.022 + 0.022, WATER_Y - 0.02, z + 0.01), r, col)
    if not felted:   # the loose weave shows as a check of lighter threads
        for k in list(g.c):
            if (k[0] + k[2]) % 3 == 0:
                g.c[k] = (214, 206, 178)
    return g


def fulling_mill(lifts=(0.9, 0.05), felted=False, wet=True, cloth=True):
    out = [(frame(), (0, 0, 0)), (shaft(), (0, 0, 0))]
    out += [(stock(x, l), (0, 0, 0)) for x, l in zip(STOCK_X, lifts)]
    if wet:
        out.append((water(), (0, 0, 0)))
    if cloth:
        out.append((cloth_in(felted), (0, 0, 0)))
    return out


def stream_bank():
    """A strip of stream beside the mill, its water running into the spout."""
    g = Grid(V)
    g.box((-1.6, -0.3, -0.5), (-0.7, -0.05, 1.0), WATER)
    g.box((-0.7, -0.3, -0.5), (-0.6, 0.02, 1.0), [(110, 96, 70)])
    return g


# --- the cloth and what is sewn from it ---------------------------------------------------

def bolt(col, fuzzy):
    g = Grid(0.02)
    for k in range(4):
        y = k * 0.06
        g.box((-0.3 + k * 0.01, y, -0.2), (0.3 - k * 0.01, y + 0.055, 0.2), col)
    if fuzzy:
        for kk in list(g.c):
            if (kk[0] * 7 + kk[2] * 3 + kk[1]) % 5 == 0:
                g.c[kk] = tuple(min(255, c + 12) for c in g.c[kk][:3])
    else:
        for kk in list(g.c):
            if (kk[0] + kk[2]) % 2 == 0:
                g.c[kk] = tuple(max(0, c - 18) for c in g.c[kk][:3])
    return g


def coat():
    g = Grid(0.02)
    g.box((-0.26, 0.0, -0.08), (0.26, 0.7, 0.08), FELT)          # body to the knee
    g.box((-0.44, 0.38, -0.07), (-0.26, 0.66, 0.07), FELT)       # sleeves
    g.box((0.26, 0.38, -0.07), (0.44, 0.66, 0.07), FELT)
    g.box((-0.12, 0.62, -0.09), (0.12, 0.72, 0.09), [(150, 140, 118)])   # collar
    g.box((-0.02, 0.0, 0.08), (0.02, 0.62, 0.1), [(150, 140, 118)])      # the front edge
    g.box((-0.27, 0.32, -0.09), (0.27, 0.36, 0.09), [(112, 72, 44)])     # belt
    return g


def hood():
    g = Grid(0.02)
    g.box((-0.16, 0.0, -0.18), (0.16, 0.3, 0.14), FELT)
    g.clear((-0.1, 0.04, 0.04), (0.1, 0.24, 0.16))
    g.box((-0.24, -0.06, -0.2), (0.24, 0.02, 0.16), FELT)        # the cape over the shoulders
    return g


def mitten():
    g = Grid(0.02)
    g.box((-0.08, 0.0, -0.05), (0.08, 0.24, 0.05), FELT)
    g.box((0.08, 0.06, -0.035), (0.13, 0.15, 0.035), FELT)       # thumb
    g.box((-0.09, 0.0, -0.06), (0.09, 0.04, 0.06), [(150, 140, 118)])
    return g


# --- lying on the ground: folded or laid flat, the size of the wool cloth and clothes ---

EDGE = [(150, 140, 118)]


def ground_bolt():
    g = Grid(0.02)
    for k in range(3):   # three folds, each a little narrower, felted (no weave)
        g.box((-0.2 + k * 0.02, k * 0.04, -0.14 + k * 0.01), (0.2 - k * 0.02, k * 0.04 + 0.04, 0.14 - k * 0.01), FELT)
    return g


def ground_coat():
    g = Grid(0.02)
    g.box((-0.18, 0.0, -0.3), (0.18, 0.04, 0.3), FELT)                 # the body laid flat
    g.box((-0.36, 0.0, -0.28), (-0.18, 0.04, -0.12), FELT)             # sleeves out to the sides
    g.box((0.18, 0.0, -0.28), (0.36, 0.04, -0.12), FELT)
    g.box((-0.1, 0.04, -0.32), (0.1, 0.06, -0.24), EDGE)               # collar
    g.box((-0.02, 0.04, -0.24), (0.02, 0.06, 0.3), EDGE)               # the front edge
    g.box((-0.18, 0.04, 0.0), (0.18, 0.06, 0.04), [(112, 72, 44)])     # belt
    return g


def ground_hood():
    g = Grid(0.02)
    g.box((-0.2, 0.0, -0.16), (0.2, 0.04, 0.16), FELT)                 # the cape
    g.box((-0.12, 0.04, -0.12), (0.12, 0.12, 0.1), FELT)               # the hood, fallen flat on it
    g.clear((-0.08, 0.06, 0.04), (0.08, 0.12, 0.12))
    return g


def ground_mittens():
    g = Grid(0.02)
    for x in (-0.1, 0.1):   # a pair
        g.box((x - 0.06, 0.0, -0.1), (x + 0.06, 0.04, 0.1), FELT)
        g.box((x + (0.06 if x > 0 else -0.1), 0.0, -0.04), (x + (0.1 if x > 0 else -0.06), 0.04, 0.04), FELT)   # thumbs out
        g.box((x - 0.06, 0.0, 0.08), (x + 0.06, 0.04, 0.12), EDGE)     # cuffs
    return g


# --- preview -------------------------------------------------------------------------

def preview(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (1800, 1320), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)

    def put(parts, at, size, label, yaw=35, pitch=24):
        im = voxel_icons.render(centred(merge_cells(parts)), size=size, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
        sheet.alpha_composite(im, at)
        dr.text((at[0] + 10, at[1] - 16), label, fill=(40, 32, 24, 255))

    person = scaled(walker(), 1.0, V)
    put(fulling_mill((0.9, 0.05)), (20, 40), 600, "Fulling mill (bronze): tappets on the drive shaft lift each stock in turn; it falls into the trough of water", yaw=35, pitch=34)
    put(fulling_mill((0.1, 0.85), felted=True), (640, 40), 540, "From the front: the stocks beat the wet cloth until it felts", yaw=-30, pitch=16)
    put(fulling_mill((0.6, 0.2)) + [(stream_bank(), (0, 0, 0)), (floor_slab(-0.6, 0.7, -0.5, 1.0), (0, 0, 0))], (1200, 40), 560, "Beside a stream or channel it fills by itself, through its spout", yaw=60, pitch=26)
    put(fulling_mill((0.4, 0.4), wet=False, cloth=False) + [(person, (0.0, 0.0, 0.85)), (floor_slab(-0.7, 0.7, -0.6, 1.2), (0, 0, 0))],
        (20, 680), 600, "Dry and empty, beside a person, for scale", yaw=50, pitch=14)
    x, y = 660, 720
    for g, label in ((bolt(WOVEN, False), "Woven wool cloth (today)"), (bolt(FELT, True), "Fulled wool cloth (new)"),
                     (coat(), "Fulled wool coat"), (hood(), "Fulled wool hood"), (mitten(), "Fulled wool mittens")):
        im = voxel_icons.render(centred(g), size=220, ss=2, yaw=math.radians(35), pitch=math.radians(24), lay=False, margin=0.08)
        sheet.alpha_composite(im, (x, y))
        dr.text((x + 6, y - 16), label, fill=(40, 32, 24, 255))
        x += 230
        if x > 1560:
            x, y = 660, y + 290
    path = os.path.join(out_dir, "fulling_v1.png")
    sheet.save(path)
    print("preview", path)


def main():
    from mill_art import part_entry, toned
    stock_piv = (0.0, BEAM[0], BEAM[1])
    parts = {"fulling.frame": (frame(), (0, 0, 0)), "fulling.shaft": (shaft(), (0, SHAFT_Y, 0)), "fulling.stock": (stock(0.0, 0.0), stock_piv),
             "fulling.water": (water(), (0, 0, 0)), "fulling.cloth.woven": (cloth_in(False), (0, 0, 0)), "fulling.cloth.felt": (cloth_in(True), (0, 0, 0))}
    models = {"_about": "Placed models of automation slice 6's fulling mill (Machines kind fulling, FullingMills, FullingViews), merged into power_models.json's parts by DriveViews; cells in voxel_icons' format, each part about its pivot (fulling.stock hangs at its pivot, drawn twice, at x -0.2 and 0.2). Made by tools/items/fulling_art.py; regenerate, don't hand-edit."}
    for k, (g, piv) in parts.items():
        models[k] = part_entry(g, piv)
    models["_pivots"] = {"fulling.shaft": [0, SHAFT_Y, 0], "fulling.stock": list(stock_piv)}
    write_lines("assets/models/power_models_fulling.json", models)
    for k, (g, _p) in parts.items():
        print("part", k, len(g.c), "cells")
    kit = centred(scaled(merge_cells(fulling_mill((0.3, 0.0), wet=False, cloth=False)), 0.5, 0.03))
    ground = {"_about": "Cell models of the fulling mill and the fulled cloth and clothes lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/fulling_art.py; regenerate, don't hand-edit."}
    ground["fulling_mill"] = {"v": kit["v"], "o": [round(x, 4) for x in kit["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in kit["c"]], "src": "tools/items/fulling_art.py"}
    for name, g in (("fulled_cloth", ground_bolt()), ("fulled_coat", ground_coat()), ("fulled_hood", ground_hood()), ("fulled_mittens", ground_mittens())):
        m = centred(g)   # loose on the ground, folded or laid flat like the wool cloth and clothes
        ground[name] = {"v": m["v"], "o": [round(x, 4) for x in m["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in m["c"]], "src": "tools/items/fulling_art.py"}
    write_lines("assets/models/voxel_items_fulling.json", ground)
    voxel_icons.render(kit, lay=False).save("assets/textures/items/fulling_mill.png")
    for name, g in (("fulled_cloth", bolt(FELT, True)), ("fulled_coat", coat()), ("fulled_hood", hood()), ("fulled_mittens", mitten())):
        voxel_icons.render(centred(g), lay=False).save("assets/textures/items/%s.png" % name)
    print("icon fulling_mill", len(kit["c"]), "cells, and the cloth and clothes")


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        main()
