"""Chunky voxel art for the picked mushrooms (asked for by Block, 2026-12-22:
mushrooms with dangerous look-alikes): one mushroom of each kind, raw and
cooked, built from the same shapes as the stands in the world
(tools/plants/plants_voxel.py, one body at a finer cell), so a picked
mushroom shows the details that tell it from its look-alike.

From each model this script writes
  - the 64x64 inventory icon, `assets/textures/items/<id>.png`, drawn with the
    art generator's isometric box renderer (`pottery_icons_voxel.py`), and
  - the ground model, an `assets/models/voxel_items.json` entry in metres,
    centred on x and z with the base at y = 0.
A cooked mushroom is the raw one shrunk a little, browned and glossy-dark.

usage (from the repository root):
  python3 -I tools/items/mushrooms_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import os
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, GEN)
sys.path.insert(0, os.path.join(HERE, "..", "plants"))
_args = sys.argv
sys.argv = [_args[0], "/tmp/mushroom_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
import plants_voxel as plv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"
KINDS = ["field_mushroom", "death_cap", "chanterelle", "false_chanterelle", "cep", "fly_agaric", "morel", "false_morel"]
# Picked mushrooms are drawn bigger than life (as the berries are), so the
# details read on a 64 px icon and on the ground.
SCALE = 1.6


def cells_of(kind):
    """The cells of one mushroom of this kind: {(x, y, z): (r, g, b)} and the cell size (m)."""
    plv.SINGLE = True
    plv.CELL = 0.006
    g = plv.SPECIES[kind][0]("fruiting", 1)
    plv.SINGLE = False
    # Lying on its side, the stem toward the viewer's right, so the icon and
    # the ground model show the gills, ring and foot as well as the cap.
    out = {}
    for (x, y, z), col in g.c.items():
        out[(-y, x, z)] = col
    lo = min(k[1] for k in out)
    return {(k[0], k[1] - lo, k[2]): c for k, c in out.items()}, g.v


def boxes_of(cells, v, cook=False):
    """Runs of same-coloured cells along x, as boxes in cm (x0, y0, z0, x1, y1, z1, colour)."""
    out = []
    rows = {}
    for (x, y, z), col in cells.items():
        if cook:
            col = cooked(col)
        rows.setdefault((y, z), []).append((x, tuple(col)))
    s = v * 100.0 * SCALE * (0.88 if cook else 1.0)
    yk = 0.85 if cook else 1.0   # cooked: slumped a little
    for (y, z), xs in rows.items():
        xs.sort()
        start, prev, col = xs[0][0], xs[0][0], xs[0][1]
        for x, c in xs[1:] + [(None, None)]:
            if x is not None and x == prev + 1 and c == col:
                prev = x
                continue
            out.append([start * s, y * s * yk, z * s, (prev + 1) * s, (y + 1) * s * yk, (z + 1) * s, col])
            if x is not None:
                start, prev, col = x, x, c
    return out


def cooked(col):
    """Browned in the heat: darker, warmer, less saturated pale parts."""
    r, g, b = col
    m = (r + g + b) / 3.0 / 255.0
    base = (112 * (0.5 + 0.5 * m), 70 * (0.5 + 0.5 * m), 36 * (0.5 + 0.5 * m))
    return (int(r * 0.3 + base[0] * 0.7), int(g * 0.3 + base[1] * 0.7), int(b * 0.3 + base[2] * 0.7))


def finish(boxes, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx = (lo[0] + hi[0]) / 2
    cz = (lo[2] + hi[2]) / 2
    out = []
    for b in boxes:
        c = b[6]
        out.append([round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
                    round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(c))
    return out


def main():
    models = {}
    for kind in KINDS:
        cells, v = cells_of(kind)
        models[kind] = boxes_of(cells, v)
        models[kind + "_cooked"] = boxes_of(cells, v, cook=True)
    icons = {}
    os.makedirs(ICON_DIR, exist_ok=True)
    for name, boxes in models.items():
        parts = [(b[:6], b[6]) for b in boxes]
        icons[name] = pv.render(parts)
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
    with open(BOX_FILE) as f:
        data = json.load(f)
    for name, boxes in models.items():
        data[name] = finish(boxes)
    out = {"_about": data.pop("_about")}
    for k in sorted(data):
        out[k] = data[k]
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print("wrote %d icons and ground models" % len(models))
    if SHEET:
        cell = 192
        names = list(icons)
        cols = 8
        rows = (len(names) + cols - 1) // cols
        sheet = Image.new("RGBA", (cell * cols, (cell + 20) * rows), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(names):
            x, y = (n // 2) * cell, (n % 2) * (cell + 20)
            big = icons[name].resize((cell - 32, cell - 32), Image.NEAREST)
            sheet.alpha_composite(big, (x + 16, y + 8))
            d.text((x + 8, y + cell - 8), name, fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
