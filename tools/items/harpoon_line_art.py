"""Chunky voxel art for the harpoon on a line (asked for by Kyle, 2026-12-24:
"a bone harpoon on a line for seals and big fish").

A long peeled shaft with a barbed bone or antler head seated in its split
tip and bound with sinew, like the Mesolithic barbed points found at Star
Carr; the line is tied at the binding, runs down the shaft and is wound in a
few turns round it above the grip, the way a hunter carries the line before
the throw. Drawn in cells in the same frame as the paddle and the wooden
spade (grip at the origin, the shaft up +Y, metres), so the held pose and
grip fit without a turn.

This script writes
  - the cell model, merged into `assets/models/voxelized.json` as
    "harpoon_line" (with "lie", so it lies flat on the ground, and a "src"
    under tools/, so HeldModels.pack_model draws it in the hand),
  - the 64x64 inventory icon `assets/textures/items/harpoon_line.png`, drawn
    with tools/items/voxel_icons.py like the other tool icons, and
  - with SHEET.png, a preview sheet (the icon large, and the model from the
    side and from above).

usage (from the repository root):
  python3 -I tools/items/harpoon_line_art.py [SHEET.png]
On a merge conflict in voxelized.json take main's file and run this again.
Run `godot --headless --path . --import` after a new icon, then
`godot --headless --path . -s res://tools/ground/write_ground_spots.gd`.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "tools", "items"))
import voxel_icons as vi   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

CELLS = "assets/models/voxelized.json"
ICON = "assets/textures/items/harpoon_line.png"
NAME = "harpoon_line"
V = 0.02   # metres a cell

PEELED = (198, 170, 120)
PEELED_D = (166, 138, 94)
PEELED_L = (214, 190, 144)
BONE = (232, 224, 202)
BONE_D = (196, 184, 156)
BONE_L = (244, 238, 222)
SINEW = (150, 120, 84)
SINEW_D = (118, 92, 62)
ROPE = (128, 116, 88)
ROPE_D = (98, 88, 64)


def model():
    c = {}

    def put(x, y, z, col):
        c[(x, y, z)] = col

    # the shaft: 2 x 2 cells (4 cm), 1.5 m from below the grip to the head
    y0, y1 = -14, 62
    for y in range(y0, y1):
        for x in (0, 1):
            for z in (0, 1):
                col = PEELED
                if (y * 7 + x * 3 + z) % 11 == 0:
                    col = PEELED_D
                elif (y + x) % 9 == 4:
                    col = PEELED_L
                put(x, y, z, col)
    # the split tip swells a little where the head is seated
    for y in range(60, 64):
        for x in (-1, 2):
            put(x, y, 0, PEELED_D)
            put(x, y, 1, PEELED_D)
    # the barbed head: 26 cm of bone, 2 x 2 then 1 x 1 to the point
    for y in range(62, 74):
        for x in (0, 1):
            for z in (0, 1):
                put(x, y, z, BONE if (y + z) % 5 else BONE_D)
    for y in range(74, 76):
        put(0, y, 0, BONE_L)
        put(1, y, 1, BONE_L)
        put(0, y, 1, BONE)
        put(1, y, 0, BONE)
    put(0, 76, 0, BONE_L)
    put(1, 76, 1, BONE_L)
    put(0, 77, 0, BONE_L)
    # barbs down one side, raked back toward the shaft
    for by in (66, 69, 72):
        put(2, by, 0, BONE_D)
        put(2, by, 1, BONE_D)
        put(3, by - 1, 0, BONE)
        put(3, by - 1, 1, BONE)
    # the sinew binding over the split
    for y in range(59, 64):
        for x in (-1, 2):
            for z in (-1, 0, 1, 2):
                put(x, y, z, SINEW if y % 2 else SINEW_D)
        for x in (0, 1):
            put(x, y, -1, SINEW if y % 2 else SINEW_D)
            put(x, y, 2, SINEW if y % 2 else SINEW_D)
    # the line: tied at the binding, down the shaft's back to the coil
    for y in range(18, 59):
        put(-1, y, 2, ROPE if y % 3 else ROPE_D)
    # the coil: four turns wound round the shaft above the grip, 8 cm across
    r = 2.6
    for turn in range(4):
        yb = 8 + turn * 3
        for k in range(28):
            a = k / 28.0 * math.tau
            x = int(round(0.5 + math.cos(a) * r))
            z = int(round(0.5 + math.sin(a) * r))
            for dy in (0, 1):
                if (x, yb + dy, z) in c and c[(x, yb + dy, z)] in (PEELED, PEELED_D, PEELED_L):
                    continue
                put(x, yb + dy, z, ROPE if (k + turn) % 4 else ROPE_D)
    xs = [k[0] for k in c]
    ys = [k[1] for k in c]
    zs = [k[2] for k in c]
    mx, my, mz = min(xs), min(ys), min(zs)
    cells = [[x - mx, y - my, z - mz] + list(col) for (x, y, z), col in sorted(c.items())]
    # origin: the grip (shaft y = 0) at the origin, shaft centred on x and z
    o = [round((mx - 1.0) * V, 4), round(my * V, 4), round((mz - 1.0) * V, 4)]
    return {"v": V, "o": o, "lie": round(3 * V, 4), "src": "tools/items/harpoon_line_art.py", "c": cells}


def main():
    sheet = sys.argv[1] if len(sys.argv) > 1 else None
    d = model()
    allc = json.load(open(CELLS))
    allc[NAME] = d
    with open(CELLS, "w") as f:
        json.dump(allc, f, separators=(",", ":"))
    vi.render(d).save(ICON)
    print("cells", len(d["c"]), "->", CELLS, "; icon ->", ICON)
    if sheet:
        big = vi.render(d, size=320, ss=2)
        side = vi.render(d, size=480, ss=2, yaw=math.radians(90), pitch=0.0, lay=False, margin=0.03)
        head = vi.render({"v": V, "o": d["o"], "c": [k for k in d["c"] if k[1] >= 55]}, size=320, ss=2,
                         yaw=math.radians(35), pitch=math.radians(20), lay=False)
        coil = vi.render({"v": V, "o": d["o"], "c": [k for k in d["c"] if k[1] <= 34]}, size=320, ss=2,
                         yaw=math.radians(35), pitch=math.radians(20), lay=False)
        icon = Image.open(ICON).resize((192, 192), Image.NEAREST)
        W, H = 1400, 520
        out = Image.new("RGB", (W, H), (58, 66, 72))
        dr = ImageDraw.Draw(out)
        for img, xy, label in [(icon, (30, 60), "icon (64 px, shown 3x)"), (big, (250, 20), "on the ground"),
                               (side, (560, 20), "held: whole length"), (head, (870, 20), "barbed bone head and binding"),
                               (coil, (1080, 160), "line wound above the grip")]:
            out.paste(img, xy, img)
            dr.text((xy[0], xy[1] + img.height - 10 if img.height < 400 else 495), label, fill=(235, 235, 230))
        out.save(sheet, quality=92)
        print("sheet ->", sheet)


if __name__ == "__main__":
    main()
