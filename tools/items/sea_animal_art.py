"""Voxel art for the sea animals out at sea (asked for by Kyle, 2026-12-24:
porpoises and dolphins, whales and beached whales, basking sharks).

- Coats (assets/textures/entities/surface_coat_<species>.png) for the
  harbour porpoise, white-beaked dolphin, basking shark and minke whale,
  made like the sea life coats (sea_life_art.coat): the perch's coat with its
  shading kept and its colours moved to the animal's ramp, with mottling
  for the shark.
- Box models of blubber and shark liver lying on the ground (assets/models/
  voxel_items_sea_animals.json, merged over voxel_items.json by VoxelItems)
  and their 64 px icons (assets/textures/items/<id>.png), rendered with
  tools/items/voxel_icons.py like the other voxel icons.

Run from the repository root:
    python3 -I tools/items/sea_animal_art.py [SHEET.png]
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
import sea_life_art  # noqa: E402
from sea_life_art import Vox, boxes_to_cells  # noqa: E402

ITEMS = "assets/textures/items/"
OUT = "assets/models/voxel_items_sea_animals.json"

COATS = {
    # dark, mid, light; speckle colour and share
    "harbour_porpoise": ([(40, 42, 46), (72, 74, 80), (104, 106, 112)], None, 0.0),
    "white_beaked_dolphin": ([(22, 23, 26), (44, 46, 50), (72, 74, 80)], None, 0.0),
    "basking_shark": ([(56, 54, 50), (94, 90, 82), (128, 124, 114)], (66, 62, 56), 0.2),
    "minke_whale": ([(34, 36, 40), (60, 62, 68), (88, 90, 98)], None, 0.0),
}

SKIN = [(56, 58, 62), (48, 50, 54)]
FAT = [(232, 220, 196), (224, 210, 184), (238, 228, 206)]
FAT_PINK = [(220, 190, 170), (214, 182, 162)]
LIVER = [(150, 100, 80), (138, 92, 74), (162, 112, 90), (126, 84, 66)]


def blubber():
    """A thick slab of creamy fat with the dark grey skin on its top."""
    m = Vox(0.01, 31)
    for x in range(-7, 8):
        for z in range(-5, 6):
            if abs(x) == 7 and abs(z) == 5:
                continue
            for y in range(0, 6):
                m.put(x, y, z, FAT_PINK if y == 0 else FAT)
            m.put(x, 6, z, SKIN)
    return m.boxes()


def shark_liver():
    """A long, soft, oily lobe, reddish brown."""
    m = Vox(0.012, 32)
    for x in range(-12, 13):
        r = 5.5 * math.sqrt(max(0.0, 1.0 - (x / 12.5) ** 2))
        for z in range(-6, 7):
            for y in range(0, 5):
                if (z / max(r, 0.1)) ** 2 + ((y - 1.5) / max(r * 0.55, 0.1)) ** 2 <= 1.0:
                    m.put(x, y, z, LIVER)
    return m.boxes()


def items():
    return {"blubber": blubber(), "shark_liver": shark_liver()}


def write_items(sheet_path=None):
    it = items()
    more = {"_about": "Box models of the sea animals' items lying on the ground (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/sea_animal_art.py; regenerate, don't hand-edit."}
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
    if sheet_path:
        s = Image.new("RGBA", (256 * len(icons), 256), (70, 74, 90, 255))
        for i, im in enumerate(icons):
            s.alpha_composite(im.resize((256, 256), Image.NEAREST), (i * 256, 0))
        s.convert("RGB").save(sheet_path)


def main():
    sea_life_art.COATS.update(COATS)
    for sp in COATS:
        sea_life_art.coat(sp)
    write_items(sys.argv[1] if len(sys.argv) > 1 else None)
    print("sea animal art written")


if __name__ == "__main__":
    main()
