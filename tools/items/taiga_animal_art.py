"""Art for the taiga's animals (asked for by Kyle, 2026-12-24), first draft,
made the way the aurochs' was (tools/items/aurochs_art.py):

- coats, assets/textures/entities/surface_coat_<species>.png, with the
  source coat's shading kept and the colours moved: the elk from the red
  deer's (dark brown), the lynx from the fox's (sandy grey, darker spots
  kept as shading), the capercaillie from the grouse's (slate black);
- icons for the elk hide chain from the red deer's and the lynx pelt chain
  from the fox's, the haired ones recoloured;
- those hides lying on the ground: the source's box models made bigger,
  written to assets/models/voxel_items_more.json (one entry a line).

Run from the repository root: python3 tools/items/taiga_animal_art.py
then tools/ground/write_ground_spots.gd.
"""
import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bee_raider_art as art  # noqa: E402

ELK = [(30, 24, 20), (64, 50, 40), (112, 92, 74)]
LYNX = [(70, 58, 46), (150, 128, 102), (214, 196, 168)]
CAPER = [(18, 18, 20), (44, 44, 48), (92, 92, 96)]
# The hides as items: lighter, so their icons show on the dark inventory.
ELK_HIDE = [(48, 38, 30), (98, 80, 64), (150, 128, 106)]
LYNX_PELT = LYNX

CHAINS = [
    ("red_deer", "elk", ("_hide", "_hide_scraped", "_hide_bare", "_rawhide"), ("_hide", "_hide_scraped"), ELK_HIDE, 1.3),
    ("fox", "lynx", ("_pelt", "_pelt_scraped", "_pelt_brained", "_fur", "_rawhide"), ("_pelt", "_pelt_scraped", "_pelt_brained", "_fur"), LYNX_PELT, 1.35),
]


def main():
    ground = json.load(open("assets/models/voxel_items.json"))
    art.recolour_image(art.ENT + "surface_coat_red_deer.png", art.ENT + "surface_coat_elk.png", ELK, True)
    art.recolour_image(art.ENT + "surface_coat_fox.png", art.ENT + "surface_coat_lynx.png", LYNX, True)
    art.recolour_image(art.ENT + "surface_coat_grouse.png", art.ENT + "surface_coat_capercaillie.png", CAPER, True)
    more = json.load(open(art.MORE))
    for src_sp, dst_sp, sufs, haired, pal, bigger in CHAINS:
        for suf in sufs:
            src, dst = src_sp + suf, dst_sp + suf
            boxes = ground[src]
            if suf in haired:
                art.recolour_image(art.ITEMS + src + ".png", art.ITEMS + dst + ".png", pal)
                boxes = art.recolour_boxes(boxes, pal)
            else:
                Image.open(art.ITEMS + src + ".png").save(art.ITEMS + dst + ".png")
            more[dst] = [[round(v * bigger, 4) for v in b[:6]] + list(b[6:9]) for b in boxes]
    keys = list(more)
    with open(art.MORE, "w") as f:
        f.write("{\n")
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(more[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


if __name__ == "__main__":
    main()
