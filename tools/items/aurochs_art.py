"""Art for the aurochs (asked for by Kyle, 2026-12-23), first draft, made the
way the badger's and bear's was (tools/items/bee_raider_art.py):

- its coat, assets/textures/entities/surface_coat_aurochs.png: the wolf's
  coat with its shading kept and the colours moved to black-brown;
- icons for its hide chain (assets/textures/items/aurochs_hide*.png and
  aurochs_rawhide.png) from the red deer's, the haired ones recoloured;
- those hides lying on the ground: the red deer's box models a third bigger,
  written to assets/models/voxel_items_more.json (one entry a line).

Run from the repository root: python3 tools/items/aurochs_art.py
then tools/ground/write_ground_spots.gd.
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bee_raider_art as art  # noqa: E402

AUROCHS = [(20, 16, 14), (52, 40, 32), (96, 76, 58)]
# The hide as an item: lighter, so its icon shows on the dark inventory.
HIDE = [(44, 32, 26), (92, 70, 54), (150, 120, 94)]
BIGGER = 1.33


def main():
    ground = json.load(open("assets/models/voxel_items.json"))
    art.recolour_image(art.ENT + "surface_coat_wolf.png", art.ENT + "surface_coat_aurochs.png", AUROCHS, True)
    more = json.load(open(art.MORE))
    for suf in ("_hide", "_hide_scraped", "_hide_bare", "_rawhide"):
        src, dst = "red_deer" + suf, "aurochs" + suf
        boxes = ground[src]
        if suf in ("_hide", "_hide_scraped"):
            art.recolour_image(art.ITEMS + src + ".png", art.ITEMS + dst + ".png", HIDE)
            boxes = art.recolour_boxes(boxes, HIDE)
        else:
            Image.open(art.ITEMS + src + ".png").save(art.ITEMS + dst + ".png")
        more[dst] = [[round(v * BIGGER, 4) for v in b[:6]] + list(b[6:9]) for b in boxes]
    keys = list(more)
    with open(art.MORE, "w") as f:
        f.write("{\n")
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(more[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


if __name__ == "__main__":
    main()
