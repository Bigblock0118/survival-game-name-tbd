"""Chunky voxel art for the spinning wheel and better cordage (asked for by
Block, 2026-12-21: "spinning wheel, and more advanced cordage and string";
questions 1490 to 1493): flax stalks, milkweed stalks, elm bast, plied
twine, laid rope and the great wheel.

Each model is a list of boxes in centimetres (x0, y0, z0, x1, y1, z1, (r, g, b)),
y up, lying on the ground like the other fibre items. From them this script
writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn with the
    art generator's isometric box renderer (`pottery_icons_voxel.py`), and
  - the ground models, `assets/models/voxel_items.json` entries in metres,
    centred on x and z with the base at y = 0, so an item lying in the world is
    the model of its icon. The great wheel set up is drawn by
    SpinningWheelModel; its ground model (dropped, not set up) is its icon's
    boxes at the wheel's real size (WHEEL_SCALE).

usage (from the repository root):
  python3 -I tools/items/cordage_art.py GENERATOR_DIR [SHEET.png]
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
sys.argv = [_args[0], "/tmp/cordage_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

TIE = [(196, 164, 112), (176, 146, 98)]
FLAX = [(176, 168, 96), (160, 154, 86), (188, 178, 108)]
FLAX_BLUE = [(112, 156, 232), (96, 140, 222)]
FLAX_BOLL = [(190, 170, 104), (172, 152, 92)]
MILK = [(150, 132, 100), (136, 118, 90), (164, 146, 112)]
MILK_POD = [(122, 110, 84), (110, 98, 74)]
SILK = [(244, 242, 236), (230, 228, 220)]
ELM = [(214, 170, 116), (196, 152, 100), (226, 184, 128)]
ELM_BARK = [(110, 88, 66), (96, 76, 58)]
TWINE = [(226, 214, 176), (196, 182, 142)]
ROPE = [(196, 168, 112), (158, 130, 84)]
WOOD = [(150, 112, 74), (168, 128, 86)]
DARK = [(104, 78, 52), (92, 68, 46)]


def bundle(seed, stalks, length, thick, cols, heads=None):
    """A sheaf of stalks lying along x, tied twice; heads(boxes, x_end, rand) adds the tops."""
    r = random.Random(seed)
    boxes = []
    for i in range(stalks):
        z = (i - stalks / 2) * thick * 1.1 + r.uniform(-0.2, 0.2)
        y = (i % 2) * thick * 0.8
        x0 = -length / 2 + r.uniform(-1.0, 1.0)
        x1 = length / 2 + r.uniform(-1.5, 1.5)
        boxes.append([round(x0, 2), round(y, 2), round(z, 2), round(x1, 2), round(y + thick, 2), round(z + thick, 2), r.choice(cols)])
        if heads:
            boxes += heads(x1, y, z, thick, r)
    w = stalks / 2 * thick * 1.1 + 0.6
    for x in (-length * 0.25, length * 0.22):
        boxes.append([x - 0.7, -0.2, -w - 0.2, x + 0.7, thick * 1.9, w + thick, TIE[0]])
    return boxes


def flax_heads(x, y, z, t, r):
    """A little spray at each top: a sky-blue flower or a tan boll on short twigs."""
    out = []
    for k in range(2):
        dz = (k - 0.5) * 1.6
        out.append([x, y, z + dz * 0.5, x + 2.0, y + 0.6, z + dz * 0.5 + 0.6, r.choice(FLAX)])
        c = r.choice(FLAX_BLUE) if r.random() < 0.6 else r.choice(FLAX_BOLL)
        out.append([x + 1.6, y, z + dz - 0.4, x + 3.2, y + 1.4, z + dz + 1.2, c])
    return out


def milk_heads(x, y, z, t, r):
    if r.random() < 0.4:
        return [[x - 4, y + t, z - 0.6, x, y + t + 1.6, z + 1.0, MILK_POD[0]], [x - 3, y + t + 1.6, z - 1.0, x + 0.5, y + t + 2.6, z + 1.6, r.choice(SILK)]]
    return []


def ribbons(seed):
    """Elm bast: a few long flat strips, pale inside, a bark edge here and there, loosely folded."""
    r = random.Random(seed)
    boxes = []
    for i in range(4):
        z = (i - 2) * 2.6
        y = i * 0.35
        x0 = -11 + r.uniform(-1, 1)
        x1 = 11 + r.uniform(-1, 1)
        boxes.append([x0, y, z, x1, y + 0.4, z + 2.2, r.choice(ELM)])
        boxes.append([x0, y, z, x1, y + 0.5, z + 0.4, r.choice(ELM_BARK)])
        # the folded end, turned back over itself
        boxes.append([x1 - 5, y + 0.4, z, x1, y + 0.8, z + 2.2, r.choice(ELM)])
    boxes.append([-2, -0.2, -6, -0.6, 2.4, 5.4, TIE[0]])
    return boxes


def coil(radius, thick, turns_per_ring, rings, cols, height_step, gap=0.0):
    """A flat coil of cord: rings of short boxes round a circle, the strand
    colours alternating every box so the twist shows."""
    boxes = []
    for k in range(rings):
        rad = radius - k * (thick + gap)
        y = k * height_step
        n = max(10, int(turns_per_ring * rad / radius))
        for s in range(n):
            a = math.tau * s / n
            x = math.cos(a) * rad
            z = math.sin(a) * rad * 0.9
            c = cols[s % 2]
            boxes.append([round(x - thick / 2, 2), round(y, 2), round(z - thick / 2, 2), round(x + thick / 2, 2), round(y + thick, 2), round(z + thick / 2, 2), c])
    return boxes


def twine():
    """A neat hank of fine twine, wound flat in thin rings, and its loose end."""
    boxes = coil(6.0, 0.9, 30, 4, TWINE, 0.45, 0.15)
    boxes += [[5.6, 0.0, -0.4, 11.0, 0.8, 0.4, TWINE[1]], [11.0, 0.0, -0.4, 12.6, 0.8, 1.4, TWINE[0]]]
    return boxes


def rope():
    boxes = coil(9.0, 1.9, 22, 3, ROPE, 0.9, 0.3)
    boxes += [[8.5, 0.0, -1.0, 15.0, 1.9, 0.9, ROPE[0]], [12.0, 0.0, -1.0, 13.0, 2.1, 0.9, ROPE[1]], [15.0, 0.0, -1.2, 16.6, 2.2, 1.1, TIE[1]]]
    return boxes


def wheel():
    """The great wheel: bench on legs, the spoked wheel on its post, the spindle head."""
    b = [[-31, 24, -6, 31, 28, -6 + 12, WOOD[0]]]
    for x, z in ((-27, -5), (-27, 5), (27, 0)):
        b.append([x - 1.2, 0, z - 1.2, x + 1.2, 24, z + 1.2, DARK[0]])
    b.append([13, 28, -5, 17, 52, -2, WOOD[1]])                         # wheel post
    b.append([-27, 28, -1.5, -23, 41, 1.5, WOOD[1]])                     # spindle post
    b.append([-36, 40, -0.4, -20, 41, 0.4, DARK[1]])                     # spindle
    b.append([-23, 39, -1.6, -21, 42, 1.6, DARK[0]])                     # whorl
    n = 44
    for s in range(n):
        a = math.tau * s / n
        x = 15 + math.cos(a) * 24
        y = 52 + math.sin(a) * 24
        b.append([round(x - 1.6, 2), round(y - 1.6, 2), -1.2, round(x + 1.6, 2), round(y + 1.6, 2), 1.2, WOOD[(s // 3) % 2]])
    for s in range(8):
        a = math.tau * s / 8
        for t in range(3, 23, 2):
            x = 15 + math.cos(a) * t
            y = 52 + math.sin(a) * t
            b.append([round(x - 0.8, 2), round(y - 0.8, 2), -0.7, round(x + 0.8, 2), round(y + 0.8, 2), 0.7, DARK[1]])
    b.append([12.5, 49.5, -1.8, 17.5, 54.5, 1.8, DARK[0]])               # hub
    for t in range(12):   # the drive band from the whorl up to the rim
        x = -22 + (15 - -22) * t / 12
        y = 41.5 + (76 - 41.5) * t / 12
        b.append([round(x - 0.5, 2), round(y - 0.5, 2), -0.3, round(x + 0.5, 2), round(y + 0.5, 2), 0.3, TIE[0]])
    return b


BOXES = {
    "flax_stalks": bundle(21, 7, 32, 1.0, FLAX, flax_heads),
    "milkweed_stalks": bundle(22, 5, 34, 1.5, MILK, milk_heads),
    "elm_bast": ribbons(23),
    "twine": twine(),
    "rope": rope(),
}
BIG = {"spinning_wheel": wheel()}
WHEEL_SCALE = 0.018   # the icon is drawn about 0.76 m tall; the wheel stands about 1.4 m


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
    for name, boxes in list(BOXES.items()) + list(BIG.items()):
        parts = [(b[:6], b[6]) for b in boxes]
        icons[name] = pv.render(parts)
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
        print("wrote icon", name)
    with open(BOX_FILE) as f:
        data = json.load(f)
    for name, boxes in BOXES.items():
        data[name] = finish(boxes)
    for name, boxes in BIG.items():
        data[name] = finish(boxes, WHEEL_SCALE)
    out = {"_about": data.pop("_about")}
    for k in sorted(data):
        out[k] = data[k]
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print("wrote", len(BOXES) + len(BIG), "ground models")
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
