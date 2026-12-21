"""Chunky voxel art for berry juicing (asked for by Block, 2026-12-21,
question 1495: mash, then strain): berry mash, elderberry mash, berry pulp
and elderberry pulp, and the hand-cranked juice press (asked for by Block,
2026-12-21), whose placed look is scripts/entities/press_voxels.gd. Built like tools/items/berries_art.py.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, lying on the ground like the other small foods. From them this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn with the
    art generator's isometric box renderer (`pottery_icons_voxel.py`), and
  - the ground models, `assets/models/voxel_items.json` entries in metres,
    centred on x and z with the base at y = 0, so an item lying in the world is
    the model of its icon.

usage (from the repository root):
  python3 -I tools/items/juicing_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import os
import random
import sys

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/juicing_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

MASH = [(168, 34, 58), (142, 26, 48), (190, 52, 74), (120, 22, 44)]
MASH_JUICE = (128, 24, 52)
ELDER_MASH = [(66, 30, 80), (52, 24, 66), (88, 48, 104), (44, 20, 54)]
ELDER_JUICE = (54, 22, 66)
PULP = [(132, 62, 66), (116, 52, 58), (150, 78, 76)]
SEED = [(196, 168, 120), (176, 148, 104)]
ELDER_PULP = [(58, 38, 60), (48, 30, 50), (74, 52, 74)]
ELDER_SEED = [(150, 120, 86)]


def pile(seed, n, radius, size, cols, rise=0.55, lift=0.0):
    """n berries (size cm cubes) heaped in a rounded pile of the given radius."""
    r = random.Random(seed)
    boxes = []
    for i in range(n):
        a = r.uniform(0, 6.2832)
        d = radius * (r.random() ** 1.2)
        x = d * __import__("math").cos(a)
        z = d * __import__("math").sin(a) * 0.8
        h = rise * (radius - d) * 0.55
        s = size * r.uniform(0.9, 1.15)
        y = lift + h
        boxes.append([round(x - s / 2, 2), round(y, 2), round(z - s / 2, 2), round(x + s / 2, 2), round(y + s, 2), round(z + s / 2, 2), r.choice(cols)])
    boxes.sort(key=lambda b: b[1])
    return boxes


def specks(seed, n, radius, cols, lift):
    """Seeds and skins showing on top of a pile."""
    r = random.Random(seed)
    math = __import__("math")
    out = []
    for i in range(n):
        a = r.uniform(0, 6.2832)
        d = radius * (r.random() ** 0.8)
        x = d * math.cos(a)
        z = d * math.sin(a) * 0.8
        y = lift + 0.45 * (radius - d) * 0.55
        out.append([round(x - 0.3, 2), round(y, 2), round(z - 0.3, 2), round(x + 0.3, 2), round(y + 0.6, 2), round(z + 0.3, 2), r.choice(cols)])
    return out


WOOD = [(150, 112, 74), (138, 102, 66), (160, 122, 82)]
WOOD_DARK = (108, 78, 50)
SLAT = [(170, 134, 92), (150, 116, 78)]
SCREW = (110, 80, 52)
LASH = (150, 128, 84)


def press():
    """The juice press as boxes, like PressVoxels but empty: trough, slatted
    basket, frame, screw and crank."""
    math = __import__("math")
    b = [[-30, 0, -25, 30, 5, 25, WOOD_DARK],                     # trough floor
         [-30, 5, -25, 30, 10, -21, WOOD_DARK], [-30, 5, 21, 30, 10, 25, WOOD_DARK],
         [-30, 5, -21, -26, 10, 21, WOOD_DARK], [26, 5, -21, 30, 10, 21, WOOD_DARK],
         [-4, 5, 25, 4, 8, 36, WOOD_DARK]]                          # spout
    for i in range(10):                                              # basket slats
        a = 6.2832 * i / 10
        x, z = 16 * math.cos(a), 16 * math.sin(a)
        b.append([round(x - 2.2, 2), 10, round(z - 2.2, 2), round(x + 2.2, 2), 40, round(z + 2.2, 2), SLAT[i % 2]])
    b.append([-17, 14, -17, 17, 17, 17, LASH])                       # hoop
    b.append([-13, 26, -13, 13, 30, 13, WOOD[2]])                    # pressing board
    b += [[-32, 0, -5, -25, 92, 5, WOOD[0]], [25, 0, -5, 32, 92, 5, WOOD[1]],
          [-32, 80, -6, 32, 92, 6, WOOD[2]],                         # crossbeam
          [-3, 30, -3, 3, 100, 3, SCREW],                            # screw
          [-4, 98, -4, 4, 104, 4, LASH],
          [-26, 99.5, -2, 26, 102.5, 2, WOOD_DARK],                  # crank bar
          [-26, 101, -2, -22, 111, 2, WOOD_DARK], [22, 101, -2, 26, 111, 2, WOOD_DARK]]
    for k in range(4):                                               # screw thread
        y = 40 + k * 12
        b.append([-4, y, -4, 4, y + 3, 4, (84, 60, 38)])
    return b


BOXES = {
    "berry_mash": [[-5.6, 0, -4.4, 5.6, 0.4, 4.4, MASH_JUICE]] + pile(21, 26, 4.8, 1.4, MASH, rise=0.6, lift=0.3),
    "elderberry_mash": [[-5.6, 0, -4.4, 5.6, 0.4, 4.4, ELDER_JUICE]] + pile(22, 26, 4.8, 1.4, ELDER_MASH, rise=0.6, lift=0.3),
    "berry_pulp": pile(23, 16, 3.8, 1.3, PULP, rise=0.5) + specks(24, 10, 3.2, SEED, 0.9),
    "elderberry_pulp": pile(25, 16, 3.8, 1.3, ELDER_PULP, rise=0.5) + specks(26, 10, 3.2, ELDER_SEED, 0.9),
    "juice_press": press(),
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
