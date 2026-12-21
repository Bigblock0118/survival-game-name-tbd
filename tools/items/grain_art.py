"""Chunky voxel art for the threshing and grain follow-ups (asked for by Block,
2026-12-21, questions 1483, 1486 and 1488): the granite and basalt slabs, the
flail and the saddle quern with its rubbing stone.

Same method as `pounding_art.py`: each model is a list of boxes in centimetres
(x0, y0, z0, x1, y1, z1, (r, g, b)), y up. This script writes the 64x64
inventory icons (`assets/textures/items/<id>.png`, drawn with the art
generator's isometric box renderer) and the ground models
(`assets/models/voxel_items_grain.json`, metres, centred on x and z, base at
y = 0), so an item lying in the world is the model of its icon.

usage (from the repository root):
  python3 -I tools/items/grain_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/grain_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_grain.json"

GRANITE = [(150, 144, 140), (136, 130, 126), (164, 156, 150), (118, 112, 110)]
GRANITE_SPECK = [(96, 90, 92), (188, 170, 160)]
BASALT = [(78, 78, 84), (66, 66, 72), (90, 90, 96), (56, 56, 62)]
BASALT_SPECK = [(104, 104, 110), (46, 46, 52)]


def slab(cols, speck, thick=9):
    """A flat natural slab, corners knocked off, a few flecks in the stone."""
    boxes = []
    for i in range(-18, 18, 3):
        for j in range(-13, 13, 3):
            if abs(i) >= 15 and abs(j) >= 10:
                continue
            for y in range(0, thick, 3):
                top = y == thick - 3
                c = speck[(i + j) % 2] if top and (i * 7 + j * 3) % 5 == 0 else cols[(i // 3 + j // 3 + y // 3) % 4]
                boxes.append([i, y, j, i + 3, y + 3, j + 3, c])
    return boxes


WOOD = [(140, 106, 70), (126, 94, 62), (154, 118, 80)]
PEEL = [(176, 146, 100), (162, 132, 90), (188, 158, 110)]
CORD = [(196, 180, 130), (176, 160, 112)]


def rod(x0, z0, length, w, cols, axis="x", y=0):
    """A straight stick of w-cm cells along x (or z), lying at height y."""
    boxes = []
    for k in range(0, length, 3):
        c = cols[(k // 3) % len(cols)]
        if axis == "x":
            boxes.append([x0 + k, y, z0, x0 + k + 3, y + w, z0 + w, c])
        else:
            boxes.append([x0, y, z0 + k, x0 + w, y + w, z0 + k + 3, c])
    return boxes


def flail():
    """A long handle, and a shorter stick lying beside it, joined by a cord loop at the ends."""
    boxes = rod(-24, -3, 36, 3, PEEL)               # the handle
    boxes += [[12, 0, -3, 15, 3, 0, CORD[0]], [12, 0, 0, 15, 3, 3, CORD[1]]]   # the lashing round its end
    boxes += [[15, 0, -2, 18, 2, 1, CORD[0]], [18, 0, -1, 21, 2, 2, CORD[1]]]   # the cord loop
    boxes += rod(21, -3, 21, 4, WOOD, y=0)           # the swinging stick
    return boxes


STRAW = [(226, 202, 132), (208, 184, 114), (236, 216, 150), (196, 170, 104)]


def straw_bedding():
    """A fluffed heap of straw: crossed layers of stalks, higher in the middle."""
    boxes = []
    for layer in range(3):
        half = 15 - layer * 3
        for k in range(-half, half, 3):
            for m in range(-12 + layer * 3, 12 - layer * 3, 6):
                c = STRAW[(k // 3 + m // 3 + layer) % 4]
                if layer % 2 == 0:
                    boxes.append([k, layer * 3, m, k + 3, layer * 3 + 3, m + 3, c])
                else:
                    boxes.append([m, layer * 3, k, m + 3, layer * 3 + 3, k + 3, c])
    return boxes


SAND = [(184, 158, 118), (170, 144, 106), (196, 170, 128), (160, 136, 100)]
SAND_DISH = [(150, 128, 94), (166, 142, 106)]
COBBLE = [(120, 114, 112), (106, 100, 100), (134, 128, 124)]


def quern():
    """A long sandstone bedstone with a dish worn into its top."""
    boxes = []
    for i in range(-24, 24, 3):
        for j in range(-12, 12, 3):
            if abs(i) >= 21 and abs(j) >= 9:
                continue
            dish = abs(i) < 15 and abs(j) < 6
            for y in range(0, 12, 3):
                if dish and y == 9:
                    continue
                c = SAND_DISH[(i + j) % 2] if dish and y == 6 else SAND[(i // 3 + j // 3 + y // 3) % 4]
                boxes.append([i, y, j, i + 3, y + 3, j + 3, c])
    return boxes


def rubbing_stone():
    """A hand-sized flat cobble."""
    boxes = []
    for i in range(-9, 9, 3):
        for j in range(-6, 6, 3):
            if abs(i) >= 6 and abs(j) >= 3:
                continue
            for y in range(0, 6, 3):
                boxes.append([i, y, j, i + 3, y + 3, j + 3, COBBLE[(i // 3 + j // 3 + y // 3) % 3]])
    return boxes


BOXES = {
    "saddle_quern": quern(),
    "rubbing_stone": rubbing_stone(),
    "flail": flail(),
    "straw_bedding": straw_bedding(),
    "granite_slab": slab(GRANITE, GRANITE_SPECK, 12),
    "basalt_slab": slab(BASALT, BASALT_SPECK, 12),
}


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
    icons = {}
    for name, boxes in BOXES.items():
        parts = [(b[:6], b[6]) for b in boxes]
        icons[name] = pv.render(parts)
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
        print("wrote icon", name)
    data = {"_about": "Box models of the chunky voxel item icons for the threshing and grain follow-ups (tools/items/grain_art.py), for those items lying in the world (VoxelItems). Each box: [x0, y0, z0, x1, y1, z1, r, g, b], metres, y up, base at y = 0."}
    for name in sorted(BOXES):
        data[name] = finish(BOXES[name])
    with open(BOX_FILE, "w") as f:
        json.dump(data, f, indent=None, separators=(",", ":"))
    print("wrote", len(BOXES), "ground models")
    if SHEET:
        cell = 256
        sheet = Image.new("RGBA", (cell * len(icons), cell + 24), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(icons):
            big = icons[name].resize((cell - 32, cell - 32), Image.NEAREST)
            sheet.alpha_composite(big, (n * cell + 16, 8))
            d.text((n * cell + 12, cell - 4), name, fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
