"""Art for the squid and octopus (asked for by Kyle, 2026-12-24).

- Coats (assets/textures/entities/surface_coat_<species>.png) for the veined
  squid (pale pink, speckled red-brown) and the curled octopus (red-brown,
  mottled), from the perch's coat like the sea life coats (sea_life_art).
- A box model of squid ink lying on the ground, a glossy dark pool
  (assets/models/voxel_items_squid.json, merged over voxel_items.json by
  VoxelItems) and its 64 px icon (assets/textures/items/squid_ink.png),
  rendered with tools/items/voxel_icons.py.

Run from the repository root:
    python3 -I tools/items/squid_art.py [SHEET.png]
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
sys.path.insert(0, os.path.join(HERE, "..", "plants"))
import voxel_icons  # noqa: E402
import sea_life_art  # noqa: E402,F401
from sea_life_art import Vox, boxes_to_cells, _lum, _ramp  # noqa: E402

ENT = "assets/textures/entities/"
ITEMS = "assets/textures/items/"
OUT = "assets/models/voxel_items_squid.json"

# dark, mid, light; spot colour and share (or None)
COATS = {
    "veined_squid": ([(170, 120, 104), (204, 160, 140), (232, 206, 192)], (130, 66, 50), 0.12),
    "curled_octopus": ([(96, 50, 34), (150, 86, 62), (196, 130, 100)], (82, 40, 28), 0.08),
}


def coat(sp):
    pal, spot, share = COATS[sp]
    im = Image.open(ENT + "surface_coat_perch.png").convert("RGBA")
    px = im.load()
    lums = [_lum(px[x, y]) for y in range(im.height) for x in range(im.width)]
    lo, hi = min(lums), max(lums)
    rnd = random.Random(sp)
    cell = 4
    dots = set()
    if spot is not None:
        for cy in range(im.height // cell):
            for cx in range(im.width // cell):
                if rnd.random() < share:
                    dots.add((cx, cy))
    for y in range(im.height):
        for x in range(im.width):
            if (x // cell, y // cell) in dots:
                col = spot
            else:
                col = _ramp(pal, (_lum(px[x, y]) - lo) / max(1.0, hi - lo))
            px[x, y] = col + (255,)
    im.save(ENT + "surface_coat_%s.png" % sp)


def ink():
    """A small glossy pool of dark ink, a little raised in the middle."""
    m = Vox(0.025, 81)
    dark = [(44, 32, 26), (36, 26, 22), (52, 38, 30)]
    shine = [(96, 80, 70)]
    for x in range(-4, 5):
        for z in range(-3, 4):
            d = math.hypot(x / 4.2, z / 3.2)
            if d > 1.0:
                continue
            m.put(x, 0, z, dark)
            if d < 0.55:
                m.put(x, 1, z, shine if (x, z) in ((-1, -1), (0, -1)) else dark)
    return m.boxes()


def write_items(sheet_path=None):
    it = {"squid_ink": ink()}
    more = {"_about": "Box models of the squid and octopus items lying on the ground (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/squid_art.py; regenerate, don't hand-edit."}
    more.update(it)
    with open(OUT, "w") as f:
        f.write("{\n")
        keys = list(more)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(more[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    icons = []
    for k, bx in it.items():
        img = voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(48))
        img.save(ITEMS + k + ".png")
        icons.append(img)
    if sheet_path:
        s = Image.new("RGBA", (192 * len(icons), 192), (70, 74, 90, 255))
        for i, im in enumerate(icons):
            s.alpha_composite(im.resize((192, 192), Image.NEAREST), (i * 192, 0))
        s.convert("RGB").save(sheet_path)


def main():
    for sp in COATS:
        coat(sp)
    write_items(sys.argv[1] if len(sys.argv) > 1 else None)
    print("squid art written")


if __name__ == "__main__":
    main()
