"""Voxel art for the seals, walrus and otter (asked for by Kyle, 2026-12-24).

- Coats (assets/textures/entities/surface_coat_<species>.png) for the grey
  seal, harbour seal and walrus, from the perch's coat like the sea life
  coats (sea_life_art), with blotches for the grey seal and small spots for
  the harbour seal; the otter's from the beaver's fur coat, recoloured.
- Box models of the skins, pelts, rawhides, furs and the walrus tusk lying
  on the ground (assets/models/voxel_items_seals.json, merged over
  voxel_items.json by VoxelItems) and their 64 px icons
  (assets/textures/items/<id>.png), rendered with tools/items/voxel_icons.py.

Run from the repository root:
    python3 -I tools/items/seal_art.py [SHEET.png]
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
import sea_life_art  # noqa: E402
from sea_life_art import Vox, boxes_to_cells, _lum, _ramp  # noqa: E402

ENT = "assets/textures/entities/"
ITEMS = "assets/textures/items/"
OUT = "assets/models/voxel_items_seals.json"

# dark, mid, light; base coat; blotch colour, blotch share, blotch size (cells)
COATS = {
    "grey_seal": ([(78, 78, 80), (112, 112, 112), (146, 144, 138)], "perch", (62, 62, 64), 0.14, 2),
    "harbour_seal": ([(96, 88, 76), (130, 122, 106), (164, 156, 136)], "perch", (66, 60, 52), 0.12, 1),
    "walrus": ([(96, 66, 54), (150, 108, 88), (190, 146, 122)], "perch", None, 0.0, 1),
    "eurasian_otter": ([(44, 32, 24), (82, 60, 44), (120, 92, 66)], "beaver", None, 0.0, 1),
}


def coat(sp):
    pal, base, speck, share, size = COATS[sp]
    im = Image.open(ENT + "surface_coat_%s.png" % base).convert("RGBA")
    px = im.load()
    lums = [_lum(px[x, y]) for y in range(im.height) for x in range(im.width)]
    lo, hi = min(lums), max(lums)
    rnd = random.Random(sp)
    cell = 4
    dots = set()
    if speck is not None:
        for cy in range(0, im.height, cell):
            for cx in range(0, im.width, cell):
                if rnd.random() < share / max(1, size * size) * 1.6:
                    for dy in range(size):
                        for dx in range(size):
                            dots.add(((cx // cell + dx) % (im.width // cell), (cy // cell + dy) % (im.height // cell)))
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if (x // cell, y // cell) in dots:
                col = speck
            else:
                col = _ramp(pal, (_lum(c) - lo) / max(1.0, hi - lo))
            px[x, y] = col + (255,)
    im.save(ENT + "surface_coat_%s.png" % sp)


def _pelt_shape(x, z, hx, hz):
    """An animal skin laid flat: a long oval with the four leg flaps."""
    if (x / hx) ** 2 + (z / hz) ** 2 <= 1.0:
        return True
    for sx in (-1, 1):
        for sz in (-1, 1):
            if abs(x - sx * (hx + 1)) <= 1 and abs(z - sz * hz * 0.55) <= 1:
                return True
    return abs(x) <= 1 and z >= hz and z <= hz + 2   # the head end


def pelt(top, under, hx, hz, seed, thick=2, rim=None, spots=None, v=0.06):
    m = Vox(v, seed)
    rnd = random.Random(seed)
    for x in range(-hx - 2, hx + 3):
        for z in range(-hz - 1, hz + 3):
            if not _pelt_shape(x, z, hx, hz):
                continue
            edge = not _pelt_shape(x + 1, z, hx, hz) or not _pelt_shape(x - 1, z, hx, hz) \
                or not _pelt_shape(x, z + 1, hx, hz) or not _pelt_shape(x, z - 1, hx, hz)
            m.put(x, 0, z, under)
            col = rim if (edge and rim) else top
            if spots and rnd.random() < spots[1]:
                col = spots[0]
            for y in range(1, thick):
                m.put(x, y, z, col)
    return m.boxes()


def tusk():
    m = Vox(0.014, 61)
    ivory = [(236, 228, 204), (226, 218, 192), (244, 238, 218)]
    root = [(200, 184, 150)]
    for i in range(0, 40):
        t = i / 39.0
        x = i - 20
        y = int(round(3 * math.sin(t * math.pi * 0.8)))
        r = 2 if t < 0.7 else 1
        for dz in range(-r, r + 1):
            for dy in range(0, r + 1):
                m.put(x, y + dy, dz, root if t < 0.12 else ivory)
    return m.boxes()


SEAL = [(108, 108, 106), (96, 96, 94), (118, 116, 112)]
SEAL_SPOT = [(60, 60, 62)]
SEAL_TAN = [(150, 140, 120), (140, 130, 110)]
OTTER = [(80, 58, 42), (72, 52, 38), (90, 66, 48)]
OTTER_TAN = [(110, 82, 58), (100, 74, 52)]
WALRUS = [(150, 108, 88), (138, 98, 80), (160, 118, 96)]
FLESH = [(196, 150, 136), (188, 140, 126)]
SCRAPED = [(226, 206, 178), (218, 198, 170)]
BRAINED = [(236, 222, 196), (230, 214, 186)]
RAW = [(212, 184, 128), (204, 176, 120), (220, 192, 136)]
LIVER = [(92, 34, 30), (82, 28, 26), (104, 40, 34)]
LIVER_COOKED = [(96, 62, 44), (86, 54, 38), (108, 70, 50)]


def liver(cols, seed):
    """A seal's liver: a dark, smooth lobed slab (sea food that poisons you)."""
    m = Vox(0.012, seed)
    for x in range(-9, 10):
        for z in range(-6, 7):
            lobe = (x / 9.0) ** 2 + (z / 6.0) ** 2
            notch = x > 2 and abs(z) < 2
            if lobe > 1.0 or notch:
                continue
            top = 3 if lobe < 0.35 else (2 if lobe < 0.75 else 1)
            for y in range(top):
                m.put(x, y, z, cols)
    return m.boxes()


def items():
    it = {}
    it["seal_skin"] = pelt(SEAL, FLESH, 6, 9, 11, spots=(SEAL_SPOT, 0.18))
    it["seal_skin_scraped"] = pelt(SEAL, SCRAPED, 6, 9, 12, spots=(SEAL_SPOT, 0.18))
    it["seal_skin_brained"] = pelt(SEAL_TAN, BRAINED, 6, 9, 13, spots=(SEAL_SPOT, 0.12))
    it["sealskin"] = pelt(SEAL_TAN, BRAINED, 6, 9, 14, rim=SEAL, spots=(SEAL_SPOT, 0.12))
    it["seal_rawhide"] = pelt(RAW, RAW, 6, 9, 15, thick=1)
    it["otter_pelt"] = pelt(OTTER, FLESH, 3, 8, 21, thick=3, v=0.045)
    it["otter_pelt_scraped"] = pelt(OTTER, SCRAPED, 3, 8, 22, thick=3, v=0.045)
    it["otter_pelt_brained"] = pelt(OTTER_TAN, BRAINED, 3, 8, 23, thick=3, v=0.045)
    it["otter_fur"] = pelt(OTTER, BRAINED, 3, 8, 24, thick=3, rim=OTTER_TAN, v=0.045)
    it["otter_rawhide"] = pelt(RAW, RAW, 3, 8, 25, thick=1, v=0.045)
    it["walrus_hide"] = pelt(WALRUS, FLESH, 8, 11, 31, thick=3, v=0.1)
    it["walrus_hide_scraped"] = pelt(WALRUS, SCRAPED, 8, 11, 32, thick=3, v=0.1)
    it["walrus_rawhide"] = pelt(RAW, RAW, 8, 11, 33, thick=2, v=0.1)
    it["walrus_tusk"] = tusk()
    it["seal_liver"] = liver(LIVER, 41)
    it["seal_liver_cooked"] = liver(LIVER_COOKED, 42)
    return it


def write_items(sheet_path=None):
    it = items()
    more = {"_about": "Box models of the seal, walrus and otter items lying on the ground (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/seal_art.py; regenerate, don't hand-edit."}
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
        s = Image.new("RGBA", (192 * 7, 192 * 2), (70, 74, 90, 255))
        for i, im in enumerate(icons):
            s.alpha_composite(im.resize((192, 192), Image.NEAREST), ((i % 7) * 192, (i // 7) * 192))
        s.convert("RGB").save(sheet_path)


def main():
    for sp in COATS:
        coat(sp)
    write_items(sys.argv[1] if len(sys.argv) > 1 else None)
    print("seal art written")


if __name__ == "__main__":
    main()
