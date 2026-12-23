#!/usr/bin/env python3
"""Icons and ground models of the floodplain's two new items (Block's biome
list, number 6), recoloured from the nearest existing item, as a first draft
until Block's art generator makes their own:

- meadowsweet_tops from yarrow_leaves: darker leaves, cream flower heads;
- meadowsweet_tea from willow_tea: a golden tea in the bowl.

Run from the repository root: python3 tools/items/floodplain_items.py
then `godot --headless --path . --import` and
`godot --headless --path . -s res://tools/ground/write_ground_spots.gd`.
"""
import colorsys
import json

from PIL import Image

ICONS = "assets/textures/items/"
MODELS = "assets/models/voxel_items.json"


def tops_rgb(r, g, b):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    if (s < 0.25 and l > 0.6) or (0.15 < h < 0.45 and l > 0.36):   # the lightest leaves -> meadowsweet's cream froth
        r2, g2, b2 = colorsys.hls_to_rgb(0.13, min(0.88, 0.55 + l * 0.6), 0.5)
    elif 0.15 < h < 0.45:             # leaves: a darker, bluer green
        r2, g2, b2 = colorsys.hls_to_rgb(h + 0.03, l * 0.8, s)
    else:                             # stems: red-tinged
        r2, g2, b2 = colorsys.hls_to_rgb(0.02, l * 0.85, min(1.0, s * 0.8 + 0.1))
    return int(r2 * 255), int(g2 * 255), int(b2 * 255)


def tea_rgb(r, g, b):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    # willow tea's red-brown -> a golden yellow-brown; the bowl's own colours alike
    if 0.0 <= h < 0.08 and s > 0.35:
        r2, g2, b2 = colorsys.hls_to_rgb(0.1, l * 1.05, s)
        return int(r2 * 255), int(g2 * 255), int(b2 * 255)
    return r, g, b


def icon(src, dst, fn):
    im = Image.open(ICONS + src + ".png").convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a:
                px[x, y] = fn(r, g, b) + (a,)
    im.save(ICONS + dst + ".png")


def main():
    icon("yarrow_leaves", "meadowsweet_tops", tops_rgb)
    icon("willow_tea", "meadowsweet_tea", tea_rgb)
    d = json.load(open(MODELS))
    for src, dst, fn in (("yarrow_leaves", "meadowsweet_tops", tops_rgb), ("willow_tea", "meadowsweet_tea", tea_rgb)):
        d[dst] = [b[:6] + list(fn(*b[6:9])) for b in d[src]]
    with open(MODELS, "w") as f:
        f.write(json.dumps(d, sort_keys=True, separators=(",", ":")))


if __name__ == "__main__":
    main()
