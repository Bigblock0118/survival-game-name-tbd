"""Voxel art for the fishing work (asked for by Kyle, 2026-12-24: fish
traps with chum bait, fish ponds, stone tidal weirs).

- Chum (`fish_chum`): a heap of pounded fish, pink-grey flesh with pale bits
  of bone and silver skin through it.

Box models of the items lying on the ground go in
assets/models/voxel_items_fishing.json (voxel_items.json's format, merged
over it by VoxelItems), and their 64 px icons (assets/textures/items/<id>.png)
are rendered from them with tools/items/voxel_icons.py, in the look of the
other voxel icons.

Run from the repository root:
    python3 -I tools/items/fishing_art.py [SHEET.png]
then `godot --headless --path . --import`.
"""
import json
import math
import os
import random
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import voxel_icons  # noqa: E402

ITEMS = "assets/textures/items/"
OUT = "assets/models/voxel_items_fishing.json"

FLESH = [(168, 112, 104), (150, 98, 92), (182, 128, 118), (136, 86, 80)]
BITS = [(214, 206, 190), (196, 200, 204), (120, 60, 58)]


def chum():
    """A low, rounded heap in 1 cm cells, flesh with flecks of bone, skin and blood."""
    r = random.Random(41)
    v = 0.01
    cells = {}
    rad = 5.5
    for x in range(-6, 7):
        for z in range(-5, 6):
            d = math.hypot(x, z * 1.15)
            if d > rad + r.uniform(-0.6, 0.4):
                continue
            h = max(1, int(round(3.2 * (1.0 - d / (rad + 1.0)) + r.uniform(-0.4, 0.6))))
            for y in range(h):
                col = r.choice(BITS) if r.random() < 0.12 else r.choice(FLESH)
                cells[(x, y, z)] = col
    xs = [k[0] for k in cells]; zs = [k[2] for k in cells]
    ox = (min(xs) + max(xs) + 1) / 2.0
    oz = (min(zs) + max(zs) + 1) / 2.0
    out = []
    for (x, y, z), c in sorted(cells.items()):
        out.append([round((x - ox) * v, 4), round(y * v, 4), round((z - oz) * v, 4),
                    round((x - ox + 1) * v, 4), round((y + 1) * v, 4), round((z - oz + 1) * v, 4)] + list(c))
    return out


def items():
    return {"fish_chum": chum()}


def boxes_to_cells(boxes):
    v = round(boxes[0][3] - boxes[0][0], 4)
    xs = [b[0] for b in boxes]; zs = [b[2] for b in boxes]
    mx, mz = min(xs), min(zs)
    c = [[round((b[0] - mx) / v), round(b[1] / v), round((b[2] - mz) / v)] + list(b[6:9]) for b in boxes]
    return {"v": v, "o": [0.0, 0.0, 0.0], "c": c}


def main():
    it = items()
    more = {"_about": "Box models of the fishing items lying on the ground (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/fishing_art.py; regenerate, don't hand-edit."}
    more.update(it)
    with open(OUT, "w") as f:
        f.write("{\n")
        keys = list(more)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(more[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    icons = []
    for k, bx in it.items():
        img = voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(38))
        img.save(ITEMS + k + ".png")
        icons.append(img)
    if len(sys.argv) > 1:
        s = Image.new("RGBA", (256 * len(icons), 256), (70, 74, 90, 255))
        for i, im in enumerate(icons):
            s.alpha_composite(im.resize((256, 256), Image.NEAREST), (i * 256, 0))
        s.convert("RGB").save(sys.argv[1])
    print("fishing art written")


if __name__ == "__main__":
    main()
