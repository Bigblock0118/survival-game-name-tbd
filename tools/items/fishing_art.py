"""Voxel art for the fishing work (asked for by Kyle, 2026-12-24: fish
traps with chum bait, fish ponds, stone tidal weirs).

- Chum (`fish_chum`): a heap of pounded fish, pink-grey flesh with pale bits
  of bone and silver skin through it.
- Live fish for the fish pond (`live_<fish>`): the fish lying on its side,
  dark back, coloured flank, pale belly, red fins on the roach and rudd, a
  long thin body for the eel.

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


# species: (length cells, depth share, back, flank, belly, fins, cell m)
LIVE = {
    "trout": (22, 0.24, (70, 72, 48), (150, 132, 86), (222, 208, 170), (120, 104, 70), 0.012),
    "perch": (18, 0.3, (64, 78, 44), (150, 160, 82), (226, 214, 170), (200, 90, 50), 0.012),
    "eel": (34, 0.08, (52, 50, 34), (92, 84, 52), (196, 180, 120), (70, 64, 42), 0.012),
    "tench": (20, 0.32, (50, 64, 36), (112, 120, 58), (196, 174, 96), (60, 66, 40), 0.012),
    "roach": (18, 0.3, (70, 80, 86), (196, 200, 204), (232, 232, 226), (196, 70, 52), 0.01),
    "rudd": (18, 0.33, (84, 82, 52), (204, 172, 92), (232, 220, 180), (200, 60, 40), 0.01),
    "bream": (22, 0.42, (64, 62, 50), (150, 128, 84), (204, 192, 160), (82, 74, 60), 0.014),
}


def live_fish(name):
    """The fish lying on its side: a lens-shaped body two cells thick, its tail fin a fork."""
    n, dep, back, flank, belly, fin, v = LIVE[name]
    cells = {}
    hmax = max(1.0, n * dep / 2.0)
    for x in range(n):
        t = x / float(n - 1)
        if name == "eel":
            h = hmax * (1.0 if t < 0.85 else 0.6)
        else:
            h = hmax * math.sin(math.pi * min(1.0, 0.15 + t * 0.95)) ** 0.8
            h = max(0.6, h) if t < 0.85 else 0.6
        for z in range(-int(round(h)), int(round(h)) + 1):
            f = (z + h) / (2.0 * h + 0.001)
            col = belly if f < 0.3 else (back if f > 0.75 else flank)
            for y in range(2):
                cells[(x, y, z)] = col
        if 0.38 < t < 0.6 and name != "eel":
            cells[(x, 2, -int(round(h)) + 1)] = fin   # the pelvic fin lying over the flank
    if name != "eel":
        for k in range(1, 4):
            for z in (-k, k):
                cells[(n - 1 + k, 0, z)] = fin
            cells[(n - 1 + k, 0, 0)] = fin
        top = int(round(hmax))
        for x in range(int(n * 0.35), int(n * 0.6)):
            cells[(x, 0, top + 1)] = fin   # the back fin
    cells[(1, 2, 1)] = (20, 20, 18)        # the eye
    xs = [k[0] for k in cells]; zs = [k[2] for k in cells]
    ox = (min(xs) + max(xs) + 1) / 2.0
    oz = (min(zs) + max(zs) + 1) / 2.0
    out = []
    for (x, y, z), c in sorted(cells.items()):
        out.append([round((x - ox) * v, 4), round(y * v, 4), round((z - oz) * v, 4),
                    round((x - ox + 1) * v, 4), round((y + 1) * v, 4), round((z - oz + 1) * v, 4)] + list(c))
    return out


def items():
    it = {"fish_chum": chum()}
    for k in LIVE:
        it["live_" + k] = live_fish(k)
    return it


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
