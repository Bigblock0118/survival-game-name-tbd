"""Chunky voxel art for the dugout canoe and its paddle (Block, question 3531:
a canoe paddled in deep water, carrying one player and a small load).

The paddle is drawn in cells like the hand-built tools of the art generator's
tools_voxel.py, in the same frame as the wooden spade (grip at the origin, the
shaft up +Y, metres), so the held pose and grip fit without a turn: a long
peeled shaft with a knob at the grip and a leaf-shaped blade, like the
Mesolithic paddles found at Star Carr and Tybrind Vig, slimmer and longer
than the spade's square blade.

The canoe is never an item lying on the ground (it is placed storage drawn
by CanoeMeshes from its log), so only its icon is made here: the same hull
CanoeMeshes builds (blunt pointed ends, the bottom rising toward them, a
hollow between solid end blocks, char on the floor), seen from above at the
icon angle.

This script writes
  - the paddle's cell model, merged into `assets/models/voxelized.json` as
    "paddle" (with "lie", so it lies flat on the ground, and a "src" under
    tools/, so HeldModels.pack_model draws it in the hand),
  - the canoe's cell model as it lies on the ground, merged in the same way
    as "dugout_canoe" (a hollowed canoe itself is drawn by CanoeMeshes);
  - the 64x64 inventory icons `assets/textures/items/paddle.png` and
    `assets/textures/items/dugout_canoe.png`, drawn with the art generator's
    isometric box renderer (`pottery_icons_voxel.py`), and
  - with SHEET.png, a preview sheet of both.

usage (from the repository root):
  python3 -I tools/items/canoe_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds tools_voxel.py and pottery_icons_voxel.py (textures/generator
in the project files). On a merge conflict in voxelized.json take main's file
and run this again. Run `godot --headless --path . --import` after a new icon,
then `godot --headless --path . -s res://tools/ground/write_ground_spots.gd`.
"""
import json
import math
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/canoe_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
import tools_voxel as tv   # noqa: E402
from tools_voxel import Grid, WOOD, WOOD_D, WOOD_L, PEELED, PEELED_D   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

CELLS = "assets/models/voxelized.json"
PADDLE_ICON = "assets/textures/items/paddle.png"
CANOE_ICON = "assets/textures/items/dugout_canoe.png"
NAME = "paddle"


def paddle():
    g = Grid(0.02)
    # the shaft: a peeled pole 1.1 m from the grip to the blade
    g.rod(0.01, 0.0, -0.22, 0.88, 0.036, PEELED, PEELED_D, 7)
    g.box(-0.02, -0.24, -0.02, 0.04, -0.2, 0.02, PEELED_D)   # grip knob
    # the leaf blade: swelling from the shaft to its widest past the middle,
    # then drawn in to a rounded tip, a cell thinner than the shaft
    steps = 28
    for s in range(steps):
        y = 0.88 + s * 0.02
        t = s / (steps - 1)
        w = 0.04 + 0.17 * math.sin(math.pi * min(1.0, t * 0.92 + 0.04)) ** 0.8
        col = WOOD_L if s % 3 else WOOD
        g.box(0.01 - w / 2, y, -0.01, 0.01 + w / 2, y + 0.02, 0.01, col)
    # a ridge down the blade's middle, carried on from the shaft
    g.box(0.0, 0.88, -0.02, 0.02, 1.24, 0.02, PEELED_D)
    return g


def laid_boxes(g):
    """The cells as boxes in centimetres, the model laid flat for the icon:
    its length (Y) along x, its thickness (Z) up and its width (X) along z."""
    out = []
    v = g.v * 100.0
    for (a, b, k), col in g.c.items():
        x, y, z = b * v, k * v, -a * v
        out.append(([x, y, z, x + v, y + v, z + v], col))
    return out


def canoe_boxes(length=4.0, r=0.32, cell=0.05):
    """The hull CanoeMeshes builds, as boxes in centimetres, its length along x."""
    out = []
    outer = [tuple(int(c * 0.66) for c in WOOD), tuple(int(c * 0.6) for c in WOOD)]
    inner = [WOOD_L, WOOD]
    rim = [tuple(min(255, int(c * 1.08)) for c in WOOD_L)]
    char = [(42, 32, 26), (58, 44, 34)]
    top = r * 1.25
    wall = 0.06
    floor_h = 0.08
    end_m = min(0.35, length * 0.1)
    nz = int(math.ceil(length * 0.5 / cell))
    nx = int(math.ceil(r / cell)) + 1
    ny = int(math.ceil((top + r * 0.2) / cell)) + 1
    v = cell * 100.0
    for iz in range(-nz, nz):
        z = (iz + 0.5) * cell
        t = length * 0.5 - abs(z)
        if t < 0.0:
            continue
        k = max(0.0, min(1.0, t / (r * 2.2)))
        w = r * (0.35 + 0.65 * math.sqrt(k))
        rise = r * 0.45 * (1.0 - k) * (1.0 - k)
        sheer = top + r * 0.18 * (1.0 - k)
        hollow = t > end_m
        for ix in range(-nx, nx):
            x = (ix + 0.5) * cell
            for iy in range(ny):
                y = (iy + 0.5) * cell
                if y > sheer:
                    continue
                d = math.hypot(x, y - (w + rise))
                if d > w:
                    continue
                if hollow and y >= rise + floor_h and d < w - wall:
                    continue
                h = abs(ix * 73856093 ^ iy * 19349663 ^ iz * 83492791)
                col = outer[h % len(outer)]
                if y > sheer - cell:
                    col = rim[0]
                elif hollow and w - wall - cell <= d < w - wall + cell and y >= rise + floor_h - cell:
                    col = inner[h % len(inner)]
                elif hollow and rise + floor_h - cell <= y < rise + floor_h + cell and d < w - wall:
                    col = char[h % 2] if abs(ix * 7 + iz * 13) % 9 < 2 else inner[h % len(inner)]
                # length along x, width along z, up y
                bx, by, bz = iz * v, iy * v, ix * v
                out.append(([bx, by, bz, bx + v, by + v, bz + v], col))
    return out


def canoe_grid(length=3.0, r=0.3, cell=0.05):
    """The hull as a cell model for the canoe's ground look (an item must
    have one; a hollowed canoe is placed storage drawn by CanoeMeshes)."""
    g = Grid(cell)
    for (x0, y0, z0, _x1, _y1, _z1), col in canoe_boxes(length, r, cell):
        g.cell(int(round(x0 / (cell * 100.0))), int(round(y0 / (cell * 100.0))), int(round(z0 / (cell * 100.0))), col)
    return g


def main():
    g = paddle()
    with open(CELLS) as f:
        data = json.load(f)
    data[NAME] = tv.entry(NAME, g)
    data[NAME]["src"] = "tools/items/canoe_art.py"
    data["dugout_canoe"] = tv.entry("dugout_canoe", canoe_grid())
    data["dugout_canoe"].pop("lie")   # made lying: it rests on its keel
    data["dugout_canoe"]["src"] = "tools/items/canoe_art.py"
    res = {"_about": data.pop("_about", "")}
    for k in sorted(data):
        res[k] = data[k]
    with open(CELLS, "w") as f:
        json.dump(res, f, separators=(",", ":"))
    print("wrote", NAME, len(g.c), "cells to", CELLS)
    icons = {NAME: pv.render(laid_boxes(g)), "dugout_canoe": pv.render(canoe_boxes())}
    icons[NAME].save(PADDLE_ICON)
    icons["dugout_canoe"].save(CANOE_ICON)
    print("wrote", PADDLE_ICON, CANOE_ICON)
    if SHEET:
        cell = 256
        sheet = Image.new("RGBA", (cell * 2, cell + 24), (44, 38, 34, 255))
        for i, (name, icon) in enumerate(icons.items()):
            sheet.alpha_composite(icon.resize((cell - 32, cell - 32), Image.NEAREST), (i * cell + 16, 8))
            ImageDraw.Draw(sheet).text((i * cell + 12, cell - 4), name, fill=(230, 226, 214, 255))
        sheet.save(SHEET)
        print("wrote", SHEET)


main()
