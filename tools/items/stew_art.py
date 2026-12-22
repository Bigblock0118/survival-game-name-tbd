"""Chunky voxel art for one-pot stew (question 330; Block's choices 2000-2002):
a wooden bowl of stew, a brown broth with pieces of meat, fish, root and
green leek in it and a few lumps standing proud, beside the porridge bowls it
is eaten like.

The bowl is the porridge bowl of Block's item sheet 08 (items_sheets_voxel.py
`bowl`), so the two read as one family. From the model this script writes
the 64x64 inventory icon (`assets/textures/items/stew.png`, drawn with the art
generator's isometric box renderer) and the ground model
(`assets/models/voxel_items.json`, metres, centred on x and z, base at y = 0).

usage (from the repository root):
  python3 -I tools/items/stew_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py and items_sheets_voxel.py
(textures/generator in the project files). Run
`godot --headless --path . --import` afterwards for a new icon.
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
sys.argv = [_args[0], "/tmp/stew_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
import items_sheets_voxel as sv   # noqa: E402
sys.argv = _args
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items.json"

BROTH = [(120, 82, 46), (108, 72, 40), (132, 92, 52)]
MEAT = [(122, 62, 48), (104, 52, 40)]
FISH = [(222, 212, 192), (204, 194, 172)]
ROOT = [(206, 184, 140), (190, 166, 120)]
LEEK = [(96, 140, 60), (76, 118, 48)]
PIECES = [MEAT, FISH, ROOT, LEEK]


def stew(rad=7, h=4, s=1.5, seed=61):
    """The porridge bowl filled with broth, pieces of the foods in it and a
    few lumps standing above the surface."""
    r = random.Random(seed)
    v = sv.V(s)
    for i in range(-rad, rad + 1):
        for k in range(-rad, rad + 1):
            d = math.hypot(i, k)
            if d > rad + 0.3:
                continue
            wall = d >= rad - 1.1
            for j in range(0, h if wall else 1):
                v.put(i, j, k, sv.WOOD if (j + int(d)) % 4 else sv.WOOD_D)
            if wall:
                continue
            for j in range(1, h - 1):
                v.put(i, j, k, r.choice(BROTH))
            if r.random() < 0.34:   # a piece showing at the surface
                v.put(i, h - 2, k, r.choice(r.choice(PIECES)))
    for (i, k, cols) in [(-3, -1, MEAT), (1, -3, ROOT), (2, 2, MEAT), (-1, 3, LEEK), (-4, 2, FISH), (3, -1, FISH)]:
        v.put(i, h - 1, k, r.choice(cols))   # lumps standing proud
    return v.parts()


MODELS = {"stew": stew()}


def finish(parts, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(p[0][i] for p in parts) for i in range(3)]
    hi = [max(p[0][i + 3] for p in parts) for i in range(3)]
    cx = (lo[0] + hi[0]) / 2
    cz = (lo[2] + hi[2]) / 2
    out = []
    for b, c in parts:
        out.append([round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
                    round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(c))
    return out


def main():
    icons = {}
    for name, parts in MODELS.items():
        icons[name] = pv.render(parts)
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
        print("wrote icon", name)
    with open(BOX_FILE) as f:
        data = json.load(f)
    for name, parts in MODELS.items():
        data[name] = finish(parts)
    out = {"_about": data.pop("_about")}
    for k in sorted(data):
        out[k] = data[k]
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print("wrote", len(MODELS), "ground model(s)")
    if SHEET:
        names = ["cattail_gruel", "acorn_gruel", "stew"]
        cell = 256
        sheet = Image.new("RGBA", (cell * len(names), cell + 24), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        for n, name in enumerate(names):
            im = icons.get(name) or Image.open(os.path.join(ICON_DIR, name + ".png")).convert("RGBA")
            big = im.resize((cell - 32, cell - 32), Image.NEAREST)
            sheet.alpha_composite(big, (n * cell + 16, 8))
            d.text((n * cell + 12, cell - 4), name, fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
