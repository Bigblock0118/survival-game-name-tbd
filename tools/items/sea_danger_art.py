"""Art for the sea animals that hurt you (asked for by Kyle, 2026-12-24).

- Coats (assets/textures/entities/surface_coat_<species>.png) for the orca, the lion's
  mane and moon jellyfish, the common stingray and the conger eel, from the
  perch's coat like the sea life coats (sea_life_art), recoloured; the
  stingray's with pale spots. The jellyfish bells themselves are drawn
  see-through (AnimalModels._glass); their coats only colour a carcass.
- A box model of the dead jellyfish lying on the ground
  (assets/models/voxel_items_sea_dangers.json, merged over voxel_items.json
  by VoxelItems) and its 64 px icon (assets/textures/items/jellyfish.png),
  rendered with tools/items/voxel_icons.py.

Run from the repository root:
    python3 -I tools/items/sea_danger_art.py [SHEET.png]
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
OUT = "assets/models/voxel_items_sea_dangers.json"

# dark, mid, light; spot colour and share (or None)
COATS = {
    "orca": ([(12, 12, 14), (22, 22, 24), (40, 40, 44)], None, 0.0),
    "lions_mane_jellyfish": ([(110, 44, 26), (160, 78, 40), (214, 140, 70)], None, 0.0),
    "moon_jellyfish": ([(176, 178, 190), (206, 208, 218), (232, 232, 240)], None, 0.0),
    "common_stingray": ([(70, 60, 46), (112, 98, 78), (146, 130, 106)], (176, 164, 140), 0.06),
    "conger_eel": ([(52, 52, 50), (88, 88, 84), (122, 120, 114)], None, 0.0),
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


def jellyfish():
    """A collapsed jellyfish on the sand: a flat, glossy pinkish disc with a
    paler rim and the four rings showing, a few tentacles trailing."""
    m = Vox(0.03, 71)
    body = [(206, 180, 176), (196, 170, 168), (214, 190, 186)]
    rim = [(226, 214, 212)]
    ring = [(186, 150, 196)]
    for x in range(-6, 7):
        for z in range(-6, 7):
            d = math.hypot(x, z)
            if d > 6.2:
                continue
            m.put(x, 0, z, rim if d > 5.2 else body)
            if d < 4.6:
                m.put(x, 1, z, body)
    for a in range(4):
        ang = a * math.pi / 2 + math.pi / 4
        cx, cz = int(round(math.cos(ang) * 2)), int(round(math.sin(ang) * 2))
        for dx in (0, 1):
            for dz in (0, 1):
                m.put(cx + dx - 1 if cx < 0 else cx + dx, 2, cz + dz - 1 if cz < 0 else cz + dz, ring)
    for t in range(3):
        ang = 0.4 + t * 2.1
        for r in range(6, 11):
            m.put(int(round(math.cos(ang + r * 0.06) * r)), 0, int(round(math.sin(ang + r * 0.06) * r)), rim)
    return m.boxes()


def write_items(sheet_path=None):
    it = {"jellyfish": jellyfish()}
    more = {"_about": "Box models of the sea danger items lying on the ground (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/sea_danger_art.py; regenerate, don't hand-edit."}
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
    print("sea danger art written")


if __name__ == "__main__":
    main()
