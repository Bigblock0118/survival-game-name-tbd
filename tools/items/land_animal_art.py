"""Voxel art for what the wild animals picked by Kyle (2026-12-28) give.

Box models of the wolverine, marten and squirrel pelts through to their furs
and rawhides, the eagle's feathers and the turtle's shell lying on the ground
(assets/models/voxel_items_land_animals.json, merged over voxel_items.json by
VoxelItems), and their 64 px icons (assets/textures/items/<id>.png), rendered
with tools/items/voxel_icons.py. The pelts are seal_art.py's shape.

Run from the repository root:
    python3 -I tools/items/land_animal_art.py [SHEET.png]
then `godot --headless --path . --import`.
"""
import json
import math
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "plants"))
import voxel_icons  # noqa: E402
from sea_life_art import Vox, boxes_to_cells  # noqa: E402
from seal_art import BRAINED, FLESH, RAW, SCRAPED, _pelt_shape  # noqa: E402

ITEMS = "assets/textures/items/"
OUT = "assets/models/voxel_items_land_animals.json"

# animal: fur, its tanned tone, the pale mark, half width, half length, voxel
FURS = {
    "wolverine": ([(54, 38, 28), (44, 31, 24), (70, 50, 36)], [(92, 64, 44), (80, 56, 40)], [(172, 134, 90)], 5, 8, 0.055),
    "marten": ([(98, 62, 38), (84, 54, 34), (114, 76, 48)], [(130, 90, 58), (118, 80, 52)], [(226, 196, 124)], 3, 8, 0.03),
    "squirrel": ([(164, 74, 32), (146, 62, 28), (182, 90, 42)], [(178, 104, 58), (166, 94, 52)], [(236, 226, 206)], 3, 6, 0.02),
}


def marked(name, stage, seed):
    """A pelt with the animal's mark: the wolverine's pale band down each
    side, the marten's yellow bib and the squirrel's white throat."""
    fur, tan, mark, hx, hz, v = FURS[name]
    top, under, rim, thick = {
        "pelt": (fur, FLESH, None, 3), "pelt_scraped": (fur, SCRAPED, None, 3),
        "pelt_brained": (tan, BRAINED, None, 3), "fur": (fur, BRAINED, tan, 3), "rawhide": (RAW, RAW, None, 1)}[stage]
    m = Vox(v, seed)
    on = [(x, z) for x in range(-hx - 2, hx + 3) for z in range(-hz - 1, hz + 3) if _pelt_shape(x, z, hx, hz)]
    cells = set(on)
    for x, z in on:
        edge = any(n not in cells for n in ((x + 1, z), (x - 1, z), (x, z + 1), (x, z - 1)))
        col = rim if edge and rim else top
        if stage != "rawhide":
            if name == "wolverine":
                if abs(x) == hx - 1 and -hz + 3 <= z <= hz - 3:
                    col = mark
            elif z >= hz - (2 if name == "marten" else 0) and abs(x) <= 1:
                col = mark
        m.put(x, 0, z, under)
        for y in range(1, thick):
            m.put(x, y, z, col)
    return m.boxes()


def eagle_feathers():
    """Three long flight feathers, dark brown with pale shafts."""
    m = Vox(0.012, 301)
    vane = [(62, 46, 34), (52, 38, 28), (76, 58, 42)]
    base = [(150, 126, 96), (166, 142, 110)]
    shaft = [(222, 210, 184)]
    for k, (ang, y) in enumerate(((-0.26, 0), (0.0, 1), (0.26, 2))):
        ca, sa = math.cos(ang), math.sin(ang)
        for i in range(0, 40):
            t = i / 39.0
            w = 0 if t < 0.16 else 3.4 * min(1.0, (t - 0.16) * 6) * (1.0 if t < 0.8 else max(0.0, (1.0 - t) / 0.2) ** 0.6)
            for j in range(-4, 5):
                if abs(j) > w:
                    continue
                x = int(round((i - 8) * sa + j * ca))
                z = int(round((i - 20) * ca - j * sa))
                m.put(x, y, z, shaft if j == 0 else (base if t < 0.3 else vane))
    return m.boxes()


def turtle_shell():
    """The shell lying open side up: a dark bowl, yellow inside the rim."""
    m = Vox(0.014, 311)
    dark = [(38, 40, 28), (30, 32, 24), (50, 52, 34)]
    spot = [(214, 182, 62)]
    bone = [(206, 190, 150), (194, 178, 138), (216, 202, 164)]
    for x in range(-7, 8):
        for z in range(-9, 10):
            q = (x / 7.2) ** 2 + (z / 9.2) ** 2
            if q > 1.0:
                continue
            low = int(round(6 * (1.0 - math.sqrt(max(0.0, 1.0 - q)))))
            rim = q > 0.72
            for y in range(low, 7 if rim else low + 2):
                inner = y > low and not rim
                m.put(x, y, z, bone if inner else (spot if (x * 3 + z * 5 + y) % 11 == 0 else dark))
    return m.boxes()


def items():
    it = {}
    for i, name in enumerate(FURS):
        for j, stage in enumerate(("pelt", "pelt_scraped", "pelt_brained", "fur", "rawhide")):
            it["%s_%s" % (name, stage)] = marked(name, stage, 211 + i * 10 + j)
    it["eagle_feathers"] = eagle_feathers()
    it["turtle_shell"] = turtle_shell()
    return it


def main():
    it = items()
    with open(OUT, "w") as f:
        f.write('{\n  "_about": "Box models of the wolverine, marten, squirrel, eagle and turtle items lying on the ground (voxel_items.json\'s format), merged over it by VoxelItems. Made by tools/items/land_animal_art.py; regenerate, don\'t hand-edit."')
        for k, bx in it.items():
            f.write(",\n  %s: %s" % (json.dumps(k), json.dumps(bx, separators=(",", ":"))))
        f.write("\n}\n")
    icons = []
    for k, bx in it.items():
        img = voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(48))
        img.save(ITEMS + k + ".png")
        icons.append(img)
    if len(sys.argv) > 1:
        s = Image.new("RGBA", (160 * 6, 160 * 3), (70, 74, 90, 255))
        for i, im in enumerate(icons):
            s.alpha_composite(im.resize((160, 160), Image.NEAREST), ((i % 6) * 160, (i // 6) * 160))
        s.convert("RGB").save(sys.argv[1])
    print("%d item models and icons written" % len(it))


if __name__ == "__main__":
    main()
