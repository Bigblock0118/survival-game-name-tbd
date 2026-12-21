"""Chunky voxel art for antler working (asked for by Block, 2026-12-21): the
burin, an antler blank, the bone fishhook and the bone hook and line.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, colour
key), y up, lying flat on the ground like the other small tools. From them
this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn with the
    art generator's isometric box renderer (`pottery_icons_voxel.py`, also used
    for the mining and copper icons), and
  - the ground models, `assets/models/voxel_items.json` entries in metres,
    centred on x and z with the base at y = 0 (the same `finish` step as the
    art generator's `export_voxel_items.py`), so an item lying in the world is
    the model of its icon.

usage (from the repository root):
  python3 -I tools/items/antler_working_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import os
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/antler_working_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

COL = {
    "chert": (179, 152, 141), "chert_l": (203, 178, 166), "chert_d": (143, 122, 113),
    "antler": (198, 178, 142), "antler_l": (224, 212, 184), "antler_d": (158, 139, 105),
    "bone": (232, 224, 202), "bone_d": (190, 180, 156),
    "cord": (166, 138, 94), "cord_d": (132, 110, 75),
}

BOXES = {
    # a chert flake with a steep chisel corner: the burin spall struck off its end
    "burin": [
        [-4, 0, -2.5, 3, 1.1, 2.5, "chert"], [-3, 1.1, -1.8, 2, 1.7, 1.8, "chert_l"],
        [-4, 0, -2.5, -3.2, 0.9, 2.5, "chert_d"], [3, 0, -1, 5.2, 0.9, 1, "chert"],
        [5.2, 0, -0.6, 6.2, 0.7, 0.6, "chert_l"], [-1, 0, 2.5, 2.5, 0.7, 3.2, "chert_d"]],
    # a long straight splinter levered out between two grooves, cut end square, point tapered
    "antler_blank": [
        [-7, 0, -0.9, 6.5, 0.8, 0.9, "antler"], [-6.5, 0.8, -0.55, 6, 1.2, 0.55, "antler_l"],
        [-7, 0, -0.9, -6, 0.6, 0.9, "antler_d"], [6.5, 0, -0.55, 8.5, 0.6, 0.55, "antler"],
        [8.5, 0, -0.3, 9.2, 0.4, 0.3, "antler_l"], [-3, 0, -0.9, -2.2, 0.5, 0.9, "antler_d"]],
    # an awl whittled from a blank: a grip end, a shaft and a tapered point
    "antler_awl": [
        [-5, 0, -0.9, 0.5, 1.2, 0.9, "antler"], [-4.5, 1.2, -0.6, 0, 1.7, 0.6, "antler_l"],
        [0.5, 0, -0.7, 4.5, 0.9, 0.7, "antler"], [4.5, 0, -0.35, 6.5, 0.6, 0.35, "antler_l"],
        [-5, 0, -0.9, -4, 0.5, 0.9, "antler_d"]],
    # a thin eyed needle: the shaft, a rounded point and the eye as a dark ring
    "antler_needle": [
        [-6.5, 0, -0.5, 4.5, 0.7, 0.5, "antler"], [4.5, 0, -0.45, 6.5, 0.55, 0.45, "antler_l"],
        [-4, 0.7, -0.5, -2.6, 1.2, 0.5, "antler_d"], [-4, 0, -0.5, -2.6, 0.7, 0.5, "antler_d"],
        [-6.5, 0, -0.5, -6, 0.6, 0.5, "antler_d"]],
    # shank, bend, point and a barb: a barbless-looking hook made for a line
    "bone_fishhook": [
        [-0.9, 0, -3.2, 0, 0.9, 3, "bone"], [-1.3, 0, -3.6, 0.4, 0.9, -3.2, "bone_d"],
        [-0.9, 0, 3, 2.5, 0.9, 3.9, "bone"], [1.6, 0, 0.8, 2.5, 0.9, 3, "bone"],
        [1.0, 0, 1.4, 1.6, 0.9, 2.1, "bone_d"], [1.9, 0, 0.3, 2.3, 0.7, 0.8, "bone_d"]],
    "bone_hook_line": [
        [-4, 0, -4, 4, 1, -3, "cord"], [-4, 0, 3, 4, 1, 4, "cord"], [-4, 0, -3, -3, 1, 3, "cord"],
        [3, 0, -3, 4, 1, 3, "cord"], [-3, 1, -3, 3, 1.6, -2.4, "cord_d"], [3.5, 0.2, 0, 7, 0.8, 0.6, "cord"],
        [7, 0, -0.3, 7.7, 0.8, 3, "bone"], [7.7, 0, 2.3, 9.2, 0.8, 3, "bone"], [8.6, 0, 1.4, 9.2, 0.8, 2.3, "bone_d"]],
}


def finish(boxes, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx = (lo[0] + hi[0]) / 2
    cz = (lo[2] + hi[2]) / 2
    out = []
    for b in boxes:
        c = COL[b[6]]
        out.append([round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
                    round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(c))
    return out


def main():
    icons = {}
    for name, boxes in BOXES.items():
        parts = [(b[:6], COL[b[6]]) for b in boxes]
        icons[name] = pv.render(parts)
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
        print("wrote icon", name)
    with open(BOX_FILE) as f:
        data = json.load(f)
    for name, boxes in BOXES.items():
        data[name] = finish(boxes)
    # keep the file's order: the _about key first, the rest sorted, as the art generator writes it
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
