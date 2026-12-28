"""Voxel art for the ox cart (Block, 2026-12-28: "Bronze, carts: oxen pull them, so
roads become worth building"; docs/design/draft-animals.md):

- the cart's bed: plank floor on two long sills, low staked sides, open at the back,
  and two shafts running forward either side of the ox;
- its axle, squared under the bed and rounded where the wheels sit;
- one wheel: three thick planks side by side, held by two battens let in across
  them, with a round hub and a bronze pin through the axle's end;
- the wheel as an item, and both icons.

Two-wheeled carts with plank disc wheels are what Bronze Age Europe drove (the
Flag Fen and Must Farm wheels); spoked wheels came with chariots.
Run from the repository root: python3 -I -B tools/items/cart_art.py writes the parts,
the ground models and the icons; --preview FILE writes a picture of them instead.
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402
from mill_art import Grid, PLANK, PLANK_D, POST, AXLE, merge_cells, centred, part_entry, toned  # noqa: E402
from power_art import scaled, write_lines  # noqa: E402

V = 0.05
WHEEL_R = 0.55
WHEEL_X = 0.72      # the middle of a wheel from the middle of the cart
BRONZE = [(196, 142, 70), (184, 130, 62), (208, 156, 84)]
ROPE = [(196, 164, 110), (178, 146, 94)]
SEAM = [(96, 74, 50)]


def wheel():
    """A disc wheel across the X axis about the origin, its battens on the +X face."""
    g = Grid(V)
    n = int(WHEEL_R / V) + 1
    for j in range(-n, n):
        for k in range(-n, n):
            y, z = (j + 0.5) * V, (k + 0.5) * V
            d = math.hypot(y, z)
            if d > WHEEL_R:
                continue
            seam = k in (-5, 4)
            col = PLANK_D if d > WHEEL_R - V * 1.4 else SEAM if seam else PLANK
            for i in (-1, 0):
                g.put_pt(((i + 0.5) * V, y, z), col)
    for y in (-0.3, 0.2):
        half = math.sqrt(WHEEL_R ** 2 - (abs(y) + 0.1) ** 2) - V
        g.box((V, y, -half), (2 * V, y + 0.1, half), POST)
    for i in range(-3, 4):
        for j in range(-3, 3):
            for k in range(-3, 3):
                y, z = (j + 0.5) * V, (k + 0.5) * V
                if math.hypot(y, z) <= 0.14:
                    g.put_pt(((i + 0.5) * V, y, z), AXLE if math.hypot(y, z) < 0.08 else POST)
    g.box((3 * V, -0.1, -0.025), (4 * V, 0.1, 0.025), BRONZE)
    return g


def axle():
    """The axle, squared under the bed; its pivot is its own middle."""
    g = Grid(V)
    g.box((-0.5, -0.1, -0.1), (0.5, 0.1, 0.1), AXLE)
    return g


def bed():
    """The cart's body with its shafts forward (+Z), axle height at WHEEL_R."""
    g = Grid(V)
    floor = WHEEL_R + 0.2
    for x in (-0.5, 0.4):
        g.box((x, WHEEL_R + 0.1, -0.95), (x + 0.1, floor, 0.95), POST)
        g.box((x, WHEEL_R - 0.05, -0.15), (x + 0.1, WHEEL_R + 0.1, 0.15), POST)
    for n in range(9):
        z = -0.9 + n * 0.2
        g.box((-0.55, floor, z), (0.55, floor + V, z + 0.2), PLANK if n % 2 else PLANK_D)
    for x in (-0.55, 0.5):
        for z in (-0.85, -0.3, 0.25, 0.8):
            g.box((x, floor + V, z), (x + V, floor + 0.5, z + V), POST)
        for y in (0.12, 0.32):
            g.box((x, floor + y, -0.9), (x + V, floor + y + 0.1, 0.9), PLANK)
    for y in (0.12, 0.32):
        g.box((-0.5, floor + y, 0.85), (0.5, floor + y + 0.1, 0.9), PLANK)
    for s in (-1, 1):
        a = (0.45 * s, WHEEL_R + 0.15, 0.7)
        b = (0.47 * s, WHEEL_R + 0.62, 3.35)
        g.rod(a, b, 0.05, AXLE)
        for z in (0.85, 0.75):
            g.box((0.38 * s, WHEEL_R + 0.1, z), (0.52 * s, WHEEL_R + 0.25, z + V), ROPE)
        g.box((0.4 * s, WHEEL_R + 0.52, 3.2), (0.54 * s, WHEEL_R + 0.95, 3.25), ROPE)
    return g


def moved(g, dx, dy, dz, flip=False):
    """The grid's cells moved (and mirrored across X)."""
    out = Grid(g.v)
    for (i, j, k), col in g.c.items():
        x = (i + 0.5) * g.v
        out.put_pt(((-x if flip else x) + dx, (j + 0.5) * g.v + dy, (k + 0.5) * g.v + dz), col)
    return out


def whole():
    """The cart with its wheels on."""
    return merge_cells([(bed(), (0, 0, 0)), (moved(axle(), 0, WHEEL_R, 0), (0, 0, 0)),
                        (moved(wheel(), WHEEL_X, WHEEL_R, 0), (0, 0, 0)),
                        (moved(wheel(), -WHEEL_X, WHEEL_R, 0, True), (0, 0, 0))])


def kits():
    """The items: the cart's bed and one wheel leaning."""
    frame = merge_cells([(bed(), (0, 0, 0)), (moved(axle(), 0, WHEEL_R, 0), (0, 0, 0))])
    return {"cart_bed": centred(scaled(frame, 0.35)), "cart_wheel": centred(scaled(moved(wheel(), 0, 0, 0, True), 0.7))}


def main():
    models = {"_about": "The ox cart's parts (CartModels): bed with its shafts, axle and one wheel about its middle, cells in voxel_icons' format. Made by tools/items/cart_art.py; regenerate, don't hand-edit."}
    for k, g in {"cart.bed": bed(), "cart.axle": axle(), "cart.wheel": wheel()}.items():
        models[k] = part_entry(g)
        print("part", k, len(g.c), "cells")
    write_lines("assets/models/cart_models.json", models)
    ground = {"_about": "The cart's bed and wheel lying on the ground, in voxelized.json's format, merged by VoxelItems. Made by tools/items/cart_art.py; regenerate, don't hand-edit."}
    for k, d in kits().items():
        ground[k] = {"v": d["v"], "o": [round(x, 4) for x in d["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in d["c"]], "src": "tools/items/cart_art.py"}
        voxel_icons.render(d, lay=False).save("assets/textures/items/%s.png" % k)
    write_lines("assets/models/voxel_items_cart.json", ground)


def preview(path):
    sheet = Image.new("RGBA", (1100, 420), (226, 220, 206, 255))
    sheet.alpha_composite(voxel_icons.render(centred(whole()), size=400, ss=2, lay=False), (10, 10))
    for n, d in enumerate(kits().values()):
        sheet.alpha_composite(voxel_icons.render(d, size=300, ss=2, lay=False), (430 + 330 * n, 60))
    sheet.save(path)


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        main()
