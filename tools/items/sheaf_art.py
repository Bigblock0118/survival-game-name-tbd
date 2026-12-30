"""Voxel art for bound sheaves of grain (Block, 2026-12-29: "Bind reaped grain
into sheaves and stand them to dry before threshing"): einkorn, wild barley,
emmer and domestic barley, each once green from the field and once dried gold.

A sheaf stands on its butts, drawn in at the band and spread at the ears. The
cell models go in assets/models/voxel_items_sheaves.json (voxel_items.json's
format, merged over it by VoxelItems) and the 64 px icons are rendered from the
same cells with tools/items/voxel_icons.py.

Run from the repository root:
    python3 -I tools/items/sheaf_art.py [SHEET.png]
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
OUT = "assets/models/voxel_items_sheaves.json"
V = 0.024          # m a cell
TALL = 25          # cells, butts to ears
BAND = 10          # the tie's height
# grain: (ears dried, ears green, whiskers dried, whiskers green, long whiskers)
GRAINS = {
    "einkorn": ((190, 146, 74), (142, 146, 72), (214, 184, 116), (166, 172, 100), False),
    "barley": ((206, 172, 96), (150, 160, 84), (230, 206, 142), (180, 188, 118), True),
    "emmer": ((214, 158, 62), (152, 152, 66), (232, 194, 110), (176, 178, 96), False),
    "domestic_barley": ((226, 192, 104), (160, 170, 88), (240, 218, 150), (188, 196, 124), True),
}
STRAW = {True: [(214, 184, 108), (200, 168, 92), (226, 200, 128), (186, 154, 84)],
         False: [(126, 144, 72), (112, 130, 62), (142, 158, 84), (100, 118, 56)]}
TIE = {True: (138, 98, 46), False: (206, 180, 104)}


def radius(y):
    """How far out the stalks stand at height y, in cells."""
    if y <= BAND:
        return 2.2 + 2.6 * ((BAND - y) / BAND) ** 1.1
    return 2.2 + 4.6 * ((y - BAND) / (TALL - BAND)) ** 1.1


def sheaf(grain, dry):
    r = random.Random(29)
    ear_d, ear_g, hair_d, hair_g, long_hair = GRAINS[grain]
    ear, hair = (ear_d, hair_d) if dry else (ear_g, hair_g)
    cells = {}
    ears_from = TALL - 7
    for y in range(TALL):
        rad = radius(y)
        n = int(rad) + 2
        for x in range(-n, n + 1):
            for z in range(-n, n + 1):
                d = math.hypot(x, z)
                turn = (math.atan2(z, x) + math.pi) / (2 * math.pi)
                stalk = int(turn * 18)
                far = rad + (0.5 if stalk % 3 == 0 else 0.0)
                if d > far or (d < far - 1.8 and 0 < y < TALL - 1):
                    continue   # the inside isn't seen
                if y == 0 and stalk % 4 == 1 and d > rad - 1.0:
                    continue   # butts not quite level
                if y >= ears_from:
                    top = TALL - (stalk * 5 % 4)
                    if y >= top:
                        continue
                    gap = (stalk + int(d)) % 3 == 0
                    if gap and y < ears_from + 2:
                        c = r.choice(STRAW[dry])
                    else:
                        k = 1.0 + 0.09 * ((y + stalk) % 3 - 1)
                        c = tuple(min(255, int(v * k)) for v in ear)
                else:
                    c = STRAW[dry][(stalk * 3 + y // 5) % 4]
                cells[(x, y, z)] = c
    for (x, z) in {(x, z) for (x, y, z) in cells if y == BAND}:   # the twist of straw round it
        cells[(x, BAND, z)] = TIE[dry]
        if (x + z) % 2 == 0:
            cells[(x, BAND + 1, z)] = tuple(int(v * 0.86) for v in TIE[dry])
    for side in (-1, 1):   # its two ends, twisted under
        cells[(3, BAND - (side < 0), side)] = TIE[dry]
    for i in range(16):   # whiskers over the ears
        a = i * 2.4
        rad = radius(TALL - 1) * (0.35 + 0.6 * ((i * 7) % 10) / 10.0)
        x, z = int(round(math.cos(a) * rad)), int(round(math.sin(a) * rad))
        top = max((k[1] for k in cells if k[0] == x and k[2] == z), default=TALL - 2)
        for y in range(top + 1, top + (3 if long_hair else 2)):
            cells[(x, y, z)] = hair
    return cells


def boxes(cells):
    out = []
    for (x, y, z), c in sorted(cells.items()):
        out.append([round((x - 0.5) * V, 4), round(y * V, 4), round((z - 0.5) * V, 4),
                    round((x + 0.5) * V, 4), round((y + 1) * V, 4), round((z + 0.5) * V, 4)] + list(c))
    return out


def main():
    made = {}
    for grain in GRAINS:
        made[grain + "_sheaf"] = sheaf(grain, False)
        made[grain + "_sheaf_dry"] = sheaf(grain, True)
    more = {"_about": "Standing sheaves of grain, green and dried (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/sheaf_art.py; regenerate, don't hand-edit."}
    more.update({k: boxes(c) for k, c in made.items()})
    with open(OUT, "w") as f:
        f.write("{\n" + ",\n".join("  %s: %s" % (json.dumps(k), json.dumps(v, separators=(",", ":"))) for k, v in more.items()) + "\n}\n")
    icons = []
    for k, cells in made.items():
        d = {"v": V, "o": [0.0, 0.0, 0.0], "c": [[x, y, z] + list(c) for (x, y, z), c in cells.items()]}
        im = voxel_icons.render(d, lay=False)
        im.save(ITEMS + k + ".png")
        icons.append(im)
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (len(icons) * 200, 200), (58, 50, 42, 255))
        for i, im in enumerate(icons):
            big = im.resize((192, 192), Image.NEAREST)
            sheet.paste(big, (i * 200 + 4, 4), big)
        sheet.save(sys.argv[1])
    print("cells:", {k: len(c) for k, c in made.items()})


if __name__ == "__main__":
    main()
