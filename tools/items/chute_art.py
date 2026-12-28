"""Voxel art for moving things between stores and machines (Block, 2026-12-28, questions 100801 to
100804; docs/roadmap/automation.md):
  plank_chute     a sloping plank trough on two trestles, a metre long: what goes in its high end
                  slides out of its low end
  plank_hopper    a square plank box on four legs narrowing to a spout at the front, which lets
                  what is in it down into whatever stands in front
  sorting_gate    a chute with a hinged flap and a side trough: one chosen thing runs straight on,
                  everything else is turned aside; a stone on the flap's lever holds it over
  belt_conveyor   a leather belt over wooden rollers in a low frame, a grooved pulley on one roller's
                  end to belt it to a mill shaft (copper)
  bucket_elevator a tall plank leg with a boot at its foot and a head at the top: a leather belt of
                  small wooden buckets lifts things up and tips them out of the spout (copper)

Local axes: what moves goes toward +Z (a chute's low end, a hopper's spout, a conveyor's far end,
the elevator's spout); a sorting gate turns the others out to +X.

Each model is a grid of 5 cm cells, y up, standing on the ground, centred on its block. From them
this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png` (tools/items/voxel_icons.py), and
  - the models, `assets/models/voxel_items_chutes.json`: boxes in metres in the format of
    voxel_items.json (VoxelItems.VOXEL_CHUTES), drawn both lying as an item and set down.

Run from the repository root: python3 -I tools/items/chute_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from moor_art import Grid   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_chutes.json"
V = 0.05

PLANK = [(160, 128, 88), (150, 119, 81), (168, 136, 95), (154, 124, 84)]   # mill_art.PLANK
PLANK_D = [(118, 92, 62), (110, 86, 58)]
POST = [(112, 86, 58), (104, 80, 54), (118, 92, 62)]
WORN = [(178, 150, 108), (172, 144, 102)]   # the trough's floor, polished by what slides down it
PEG = (92, 70, 48)
LEATHER = [(124, 82, 52), (116, 76, 48)]
LEATHER_D = (96, 62, 40)
STONE = [(152, 142, 128), (144, 134, 120)]
CU = [(186, 112, 62), (176, 104, 56)]


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def pick(cols, *k):
    return cols[_h(*k) % len(cols)]


def plank(x, y, z, run):
    """A plank's colour, its boards changing every few cells along `run`."""
    return PLANK_D[0] if _h(run // 5, 7) % 9 == 0 and run % 5 == 0 else pick(PLANK, run // 5, x, y, z)


class Fine:
    """Draws into a grid of half-size cells with coarse coordinates (`put` fills a 2x2x2 block),
    so a sloping trough can be drawn at the finer size and its slope steps half as far."""
    def __init__(self):
        self.g = Grid(V / 2)
        self.c = self.g.c

    def put(self, x, y, z, col):
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    self.g.put(2 * x + dx, 2 * y + dy, 2 * z + dz, col)

    def fine(self, x, y, z, col):
        self.g.put(x, y, z, col)


def _trough(g, z0, z1, y_hi, y_lo, x0=-4, x1=3, walls=3):
    """A plank trough along z from z0 (high, floor at y_hi) to z1 (low, floor at y_lo):
    a worn floor and a side board each side, walls cells tall. On a Fine grid the slope is drawn
    at the half-size cells."""
    f = isinstance(g, Fine)
    s = 2 if f else 1
    put = g.fine if f else g.put
    a, b = z0 * s, (z1 + 1) * s - 1
    hi, lo = y_hi * s, y_lo * s
    n = max(1, b - a)
    for z in range(a, b + 1):
        y = int(round(hi + (lo - hi) * (z - a) / n))
        for x in range(x0 * s, (x1 + 1) * s):
            put(x, y, z, pick(WORN, z // (3 * s), x // s))
            for k in range(1, s + 1):
                put(x, y - k, z, plank(x, y, z, z // s))   # the board under the floor
        for side in ((x0 - 1) * s, (x1 + 1) * s):
            for x in range(side, side + s):
                for k in range(-s, (walls + 1) * s):
                    put(x, y + k, z, PLANK_D[0] if k >= walls * s else pick(PLANK, side, z // (7 * s)))


def _trestle(g, z, y_top, x0=-5, x1=4):
    """Two legs and a cross bar under a trough at z, the bar at y_top."""
    for x in (x0, x1):
        for y in range(0, y_top):
            g.put(x, y, z, pick(POST, x, y // 3))
            g.put(x, y, z + 1, pick(POST, x, y // 3, 1))
    for x in range(x0, x1 + 1):
        g.put(x, y_top - 1, z, PLANK_D[x % 2])
        g.put(x, 2, z, PLANK_D[(x + 1) % 2])   # a low brace


def plank_chute():
    """A metre of trough falling from 85 cm at its high end to 45 cm at its low end."""
    g = Fine()
    _trough(g, -10, 9, 17, 9)
    _trestle(g, -9, 16)
    _trestle(g, 6, 10)
    return g.g


def plank_hopper():
    """A box 80 cm square, 1.55 m tall to its rim, narrowing to a spout 20 cm wide that runs out
    over the block in front 90 cm up, just above a chute's high end, so a chute or a machine's own
    hopper takes what falls."""
    g = Grid(V)
    rim, waist = 31, 24
    for y in range(waist, rim):   # the square box
        for x in range(-8, 8):
            for z in range(-8, 8):
                if x in (-8, 7) or z in (-8, 7):
                    g.put(x, y, z, plank(x, y, z, y if x in (-8, 7) else x + 20))
    for x in range(-8, 8):   # a rim board round the top
        for z in (-8, 7):
            g.put(x, rim, z, PLANK_D[0])
    for z in range(-8, 8):
        for x in (-8, 7):
            g.put(x, rim, z, PLANK_D[0])
    for k, y in enumerate(range(waist - 1, waist - 7, -1)):   # the funnel narrowing down
        w = 8 - k
        for x in range(-w, w):
            for z in range(-w, w):
                if x in (-w, w - 1) or z in (-w, w - 1):
                    g.put(x, y, z, plank(x, y, z, x + z + 40))
    for x in (-8, 7):   # the four legs, braced
        for z in (-8, 7):
            for y in range(0, waist):
                g.put(x, y, z, pick(POST, x, z, y // 3))
    for x in range(-8, 8):
        for z in (-8, 7):
            g.put(x, 4, z, PLANK_D[1])
    _trough(g, 0, 9, 18, 17, -2, 1, 2)   # the spout out to the front
    for x in range(-8, 8):   # a back rail, where it is pushed up against a store
        g.put(x, 12, -9, PLANK_D[0])
        g.put(x, 12, -10, PLANK_D[1])
    return g


def sorting_gate():
    """A chute like the plain one with an opening in its right side halfway down, a short trough
    turning out of it, and a hinged flap across the way: the flap's lever comes out on the left with
    a stone on it, and a peg on the post shows what is let through."""
    g = Fine()
    _trough(g, -10, 9, 15, 11)
    for z in range(-2, 10):   # the opening on the right
        for y in range(18, 36):
            for x in (8, 9):
                g.c.pop((x, y, z), None)
    for x in range(4, 10):   # the side trough turning out to the right, falling away
        y = 12 - (x - 4) // 2
        for z in range(-1, 5):
            g.put(x, y, z, pick(WORN, x, z))
            g.put(x, y - 1, z, plank(x, y - 1, z, x))
        for z in (-2, 5):
            for k in range(0, 3):
                g.put(x, y - 1 + k, z, plank(x, y + k, z, x))
    for k in range(6):   # the flap, standing slant across the trough
        x, z = -3 + k, 4 - k
        for y in range(14, 17):
            g.put(x, y, z, PLANK_D[0])
    for y in range(13, 19):   # its hinge post
        g.put(-5, y, 4, PEG)
    for x in range(-10, -5):   # the lever out to the left, a stone on its end
        g.put(x, 18, 4, PEG)
    for x in range(-10, -7):
        for y in range(19, 21):
            for z in range(3, 6):
                g.put(x, y, z, pick(STONE, x, y, z))
    for y in range(16, 21):   # the peg the chosen thing hangs from
        g.put(-6, y, -6, PEG)
    g.put(-5, 20, -6, PEG)
    _trestle(g, -9, 14)
    _trestle(g, 6, 11)
    return g.g


def belt_conveyor():
    """A metre-long frame 40 cm high, just under a chute's low end, three rollers across it, a
    leather belt over them, low side boards so nothing falls off, and a grooved pulley on the near
    roller's end."""
    g = Grid(V)
    top = 8
    for z in range(-10, 10):   # the frame's side rails
        for x in (-6, 5):
            for y in (top - 2, top - 1, top, top + 1):
                g.put(x, y, z, plank(x, y, z, z))
    for z in (-9, 0, 8):   # the rollers, round ends showing in the rails
        for x in range(-5, 5):
            g.put(x, top - 1, z, pick(POST, x, z))
            g.put(x, top - 1, z + 1, pick(POST, x, z, 2))
    for z in range(-10, 10):   # the belt over them, its seams laced
        for x in range(-5, 5):
            g.put(x, top, z, LEATHER_D if z % 7 == 0 else pick(LEATHER, x // 2, z))
    for z in range(-10, 10):   # the return run under the rollers
        for x in range(-5, 5):
            g.put(x, top - 3, z, LEATHER_D)
    for (x, z) in ((-6, -10), (-6, 8), (5, -10), (5, 8)):   # four legs
        for y in range(0, top - 2):
            g.put(x, y, z, pick(POST, x, z, y // 3))
            g.put(x, y, z + 1, pick(POST, x, z, y // 3, 1))
    for y in range(top - 4, top + 3):   # the grooved pulley on the -X end of the near roller
        for z in range(-12, -5):
            d = math.hypot(y + 0.5 - (top - 0.5), z + 0.5 - (-8.5))
            if d <= 3.5:
                for x in (-9, -8, -7):
                    g.put(x, y, z, LEATHER_D if x == -8 and d > 2.5 else pick(POST, y, z))
    for x in range(-9, 6):   # a brace so the footprint stays even
        g.put(x, 2, 9, PLANK_D[x % 2])
    g.put(8, 2, 9, PLANK_D[0])
    for x in range(6, 9):
        g.put(x, 2, 9, PLANK_D[1])
    return g


def bucket_elevator():
    """A plank leg 30 cm square and 2.5 m tall: a boot at its foot with an open trough at the back
    where things are fed in, a head at the top with a pulley and its axle out to the side for the
    drive, an open front so the leather belt of small buckets shows, and a spout out to the front
    two metres up."""
    g = Grid(V)
    top = 50
    for y in range(0, top):   # the leg: back and sides, open at the front between the posts
        for x in range(-4, 4):
            for z in range(-4, 4):
                side = x in (-4, 3)
                back = z == -4
                post = z == 3 and x in (-4, -3, 2, 3)
                if side or back or post:
                    g.put(x, y, z, plank(x, y, z, y))
    for y in range(0, 6):   # the boot, wider at the foot
        for x in range(-6, 6):
            for z in range(-6, 6):
                if x in (-6, 5) or z in (-6, 5) or y == 0:
                    g.put(x, y, z, plank(x, y, z, x + z))
    for z in range(-10, -6):   # the feed trough into the boot's back
        for x in range(-3, 3):
            g.put(x, 4, z, pick(WORN, x, z))
        for x in (-4, 3):
            for y in (4, 5, 6):
                g.put(x, y, z, plank(x, y, z, z))
    for y in range(top, top + 6):   # the head, a box round the pulley
        for x in range(-5, 5):
            for z in range(-5, 5):
                if x in (-5, 4) or z in (-5, 4) or y == top + 5:
                    g.put(x, y, z, plank(x, y, z, x + 3 * z))
    for x in range(-8, -5):   # the head's axle out to the side, a copper-bushed pulley on it
        g.put(x, top + 2, 0, pick(CU, x))
    for y in range(top - 1, top + 6):
        for z in range(-3, 4):
            if math.hypot(y + 0.5 - (top + 2.5), z + 0.5) <= 3.4:
                g.put(-9, y, z, pick(POST, y, z))
                g.put(-10, y, z, LEATHER_D if math.hypot(y + 0.5 - (top + 2.5), z + 0.5) > 2.6 else pick(POST, y, z, 1))
    for y in range(3, top + 3):   # the belt up the open front, a bucket every 30 cm
        g.put(-1, y, 2, LEATHER_D)
        g.put(0, y, 2, LEATHER_D)
        if y % 6 == 0:
            for x in range(-2, 2):
                for k in range(2):
                    g.put(x, y + k, 3 if k == 0 else 3, pick(PLANK_D, x))
            g.put(-2, y + 1, 3, PLANK_D[0])
            g.put(1, y + 1, 3, PLANK_D[0])
    for z in range(4, 10):   # the spout, falling away to the front two metres up
        y = 41 - (z - 4) // 2
        for x in range(-2, 2):
            g.put(x, y, z, pick(WORN, x, z))
            g.put(x, y - 1, z, plank(x, y, z, z))
        for x in (-3, 2):
            g.put(x, y, z, plank(x, y, z, z))
            g.put(x, y + 1, z, plank(x, y, z, z + 1))
    for x in range(5, 10):   # a foot brace, so the footprint stays centred
        g.put(x, 0, 0, PLANK_D[x % 2])
    return g


def hollow(g):
    """Drops cells shut in on all six sides: nobody sees them, and they cost boxes."""
    keep = {}
    for (x, y, z), col in g.c.items():
        n = [(x + 1, y, z), (x - 1, y, z), (x, y + 1, z), (x, y - 1, z), (x, y, z + 1), (x, y, z - 1)]
        if y == 0 or not all(k in g.c for k in n):
            keep[(x, y, z)] = col
    g.c = keep
    return g


MODELS = {"plank_chute": plank_chute, "plank_hopper": plank_hopper, "sorting_gate": sorting_gate,
          "belt_conveyor": belt_conveyor, "bucket_elevator": bucket_elevator}
LABELS = [("plank_hopper", "Hopper"), ("plank_chute", "Chute"), ("sorting_gate", "Sorting gate"),
          ("belt_conveyor", "Belt conveyor (copper)"), ("bucket_elevator", "Bucket elevator (copper)")]


def line_cells(made):
    """One grid of half-size cells with the pieces set a block apart in a row along +Z, hopper first,
    to show how their heights meet (for the preview sheet only)."""
    out = {}
    for n, key in enumerate(["plank_hopper", "plank_chute", "sorting_gate", "belt_conveyor", "bucket_elevator"]):
        d = made[key]
        f = int(round(d["v"] / (V / 2)))
        ox = int(round(d["o"][0] / (V / 2)))
        oz = int(round(d["o"][2] / (V / 2)))
        for c in d["c"]:
            for dx in range(f):
                for dy in range(f):
                    for dz in range(f):
                        out[(ox + c[0] * f + dx, c[1] * f + dy, oz + c[2] * f + dz + n * 40)] = tuple(c[3:6])
    g = Grid(V / 2)
    g.c = out
    return g.cells()


def main():
    boxes = {"_about": "Models for chutes, hoppers, the sorting gate, the belt conveyor and the bucket elevator, from the same cells as their inventory icons (tools/items/chute_art.py). Merged over voxel_items.json by VoxelItems."}
    made = {}
    for key, fn in MODELS.items():
        g = hollow(fn())
        d = g.cells()
        made[key] = d
        voxel_icons.render(d, size=64, ss=4, lay=False).save(os.path.join(ICON_DIR, key + ".png"))
        boxes[key] = g.boxes()
        print(key, len(d["c"]), "cells,", len(boxes[key]), "boxes")
    with open(BOX_FILE, "w") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in boxes.items()) + "\n}\n")
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (16 + 300 * len(LABELS), 1260), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, (key, label) in enumerate(LABELS):
            sheet.alpha_composite(voxel_icons.render(made[key], size=280, ss=2, lay=False), (16 + 300 * n, 8))
            sheet.alpha_composite(voxel_icons.render(made[key], size=280, ss=2, lay=False, yaw=math.radians(225)), (16 + 300 * n, 290))
            dr.text((30 + 300 * n, 580), label, fill=(40, 34, 28, 255))
            dr.text((30 + 300 * n, 596), "front, back, icon", fill=(90, 80, 70, 255))
            sheet.alpha_composite(Image.open(os.path.join(ICON_DIR, key + ".png")).convert("RGBA").resize((128, 128), Image.NEAREST), (92 + 300 * n, 620))
        dr.text((30, 770), "In a row, a block apart: hopper, chute, sorting gate, belt conveyor, bucket elevator (to the same scale)", fill=(40, 34, 28, 255))
        row = voxel_icons.render(line_cells(made), size=480, ss=2, lay=False, yaw=math.radians(-60))
        sheet.alpha_composite(row.resize((960, 480), Image.LANCZOS) if row.width != 960 else row, (16 + (300 * len(LABELS) - 960) // 2, 780))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
