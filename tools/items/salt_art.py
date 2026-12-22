"""Chunky voxel art for salt (Block chose salt, 2026-12-22; Salt, SaltSprings):
a small conical heap of coarse salt crystals as it is scraped out of a boiling pot,
off-white with grey shading and a few clear crystal cubes.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, standing on the ground. From them this script writes the 64x64 inventory
icon (`assets/textures/items/salt.png`, drawn with the art generator's
isometric box renderer) and the ground model (`assets/models/voxel_items.json`,
metres, centred on x and z with the base at y = 0).

usage (from the repository root):
  python3 -I tools/items/salt_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import random
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/salt_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"


WHITE = [(232, 229, 220), (214, 210, 199), (244, 242, 236)]
GREY = (186, 182, 172)
CLEAR = (220, 228, 232)


def heap():
    """A conical heap of salt: stepped layers, lumpy, with crystal cubes on it."""
    b = []
    b.append([-4.6, 0.0, -4.0, 4.6, 1.4, 4.0, GREY])            # base, shaded
    b.append([-4.0, 0.0, -4.6, 4.0, 1.4, -4.0, GREY])
    b.append([-4.0, 1.4, -3.6, 4.0, 3.0, 3.4, WHITE[1]])         # layers up to the top
    b.append([-3.0, 3.0, -2.8, 3.0, 4.6, 2.8, WHITE[0]])
    b.append([-2.2, 4.6, -2.0, 2.2, 6.0, 2.0, WHITE[2]])
    b.append([-1.4, 6.0, -1.2, 1.4, 7.2, 1.4, WHITE[0]])
    b.append([-0.6, 7.2, -0.6, 0.6, 7.8, 0.6, WHITE[2]])
    # lumps and clear crystal cubes on the slopes
    b.append([2.6, 3.0, -1.2, 3.8, 4.2, 0.0, WHITE[2]])
    b.append([-3.8, 3.0, 0.4, -2.6, 4.0, 1.6, WHITE[2]])
    b.append([-1.2, 4.6, 2.0, 0.2, 5.6, 3.0, CLEAR])
    b.append([1.0, 6.0, -0.4, 1.8, 6.8, 0.4, CLEAR])
    b.append([3.0, 1.4, 2.0, 4.0, 2.4, 3.0, CLEAR])
    b.append([4.6, 0.0, 1.2, 5.8, 1.0, 2.4, WHITE[1]])            # spilled crystals
    b.append([-5.6, 0.0, -1.6, -4.6, 0.8, -0.6, WHITE[0]])
    return b


BOXES = {
    "salt": heap(),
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
    with open(BOX_FILE) as f:
        data = json.load(f)
    for name, boxes in BOXES.items():
        data[name] = finish(boxes)
    out = {"_about": data.pop("_about")}
    for k in sorted(data):
        out[k] = data[k]
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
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
