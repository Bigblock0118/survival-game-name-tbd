"""Art for grey copper ore (fahlore; arsenical copper, question 332).

The grey ore lies in the same veins as the green ore, so its art is the copper
ore's with the green recoloured to a dark steel grey with a few bright glints,
and the icon's grey rock warmed to the tan of the bed it comes from, so the two
read apart at a glance. From the copper ore's art this script writes
  - `assets/textures/blocks/grey_copper_ore_{top,side,rubble}.png`,
  - `assets/textures/items/grey_copper_ore.png` and `picked_grey_ore.png`,
  - `assets/models/voxel_items_arsenic.json`, the ground models
    (VoxelItems.VOXEL_ARSENIC).

Run from the repository root: python3 -I tools/items/grey_ore_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new textures.
"""
import json
import os
import sys

from PIL import Image, ImageDraw

BLOCKS = "assets/textures/blocks"
ITEMS = "assets/textures/items"
MODELS = "assets/models/voxel_items.json"
OUT_MODELS = "assets/models/voxel_items_arsenic.json"

DARK, MID, LIGHT = (38, 42, 54), (82, 88, 106), (146, 154, 172)
GLINT = (206, 214, 228)
TAN = (1.12, 1.0, 0.82)   # the icon's grey rock, warmed


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def green(r, g, b):
    return g > r + 8 and g >= b - 6


def rock_grey(r, g, b):
    return max(r, g, b) - min(r, g, b) <= 10 and r > 50


def _mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def steel(r, g, b, key):
    """The steel grey for a green of this brightness; now and then a glint."""
    t = max(0.0, min(1.0, ((0.299 * r + 0.587 * g + 0.114 * b) - 45.0) / 110.0))
    if _h(*key) % 17 == 0:
        return GLINT
    return _mix(DARK, MID, t * 2.0) if t < 0.5 else _mix(MID, LIGHT, t * 2.0 - 1.0)


def block(src, dst):
    """A terrain face: the green patches, grown by a pixel so they read at
    a distance, in steel grey."""
    im = Image.open(os.path.join(BLOCKS, src)).convert("RGBA")
    w, h = im.size
    was = im.copy().load()
    px = im.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = was[x, y]
            near = None
            if green(r, g, b):
                near = (r, g, b)
            else:
                for dx, dy in ((1, 0), (0, 1)):   # wraps, so the face still tiles
                    n = was[(x + dx) % w, (y + dy) % h]
                    if green(*n[:3]):
                        near = n[:3]
                        break
            if near is not None:
                px[x, y] = steel(*near, (x, y)) + (a,)
    im.save(os.path.join(BLOCKS, dst))


def icon(src, dst):
    im = Image.open(os.path.join(ITEMS, src)).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if green(r, g, b):
                px[x, y] = steel(r, g, b, (x // 3, y // 3)) + (a,)
            elif rock_grey(r, g, b):
                px[x, y] = tuple(min(255, int(c * k)) for c, k in zip((r, g, b), TAN)) + (a,)
    im.save(os.path.join(ITEMS, dst))


def boxes(model):
    out = []
    for n, bx in enumerate(model):
        r, g, b = bx[6:9]
        if green(r, g, b):
            col = list(steel(r, g, b, (n, 3)))
        elif rock_grey(r, g, b):
            col = [min(255, int(c * k)) for c, k in zip((r, g, b), TAN)]
        else:
            col = [r, g, b]
        out.append(bx[:6] + col + bx[9:])
    return out


def main():
    for face, src in [("top", "copper_ore_top"), ("side", "copper_ore_side"), ("rubble", "copper_ore_rubble")]:
        block(src + ".png", "grey_copper_ore_%s.png" % face)
    icon("copper_ore.png", "grey_copper_ore.png")
    icon("picked_ore.png", "picked_grey_ore.png")
    old = json.load(open(MODELS))
    made = {"_about": "Ground models for the grey copper ore, the copper ore's recoloured (tools/items/grey_ore_art.py). Merged over voxel_items.json by VoxelItems.",
            "grey_copper_ore": boxes(old["copper_ore"]), "picked_grey_ore": boxes(old["picked_ore"])}
    with open(OUT_MODELS, "w") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in made.items()) + "\n}\n")
    if len(sys.argv) > 1:
        sheet = Image.new("RGBA", (16 + 5 * 272, 2 * 300 + 16), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        cols = [("blocks/%s_top", "rock face"), ("blocks/%s_side", "rock side"), ("blocks/%s_rubble", "rubble"),
                ("items/%s", "ore"), ("items/%s", "picked")]
        for row, (name, picked, label) in enumerate([("copper_ore", "picked_ore", "Green copper ore (now)"),
                                                     ("grey_copper_ore", "picked_grey_ore", "Grey copper ore (new)")]):
            for i, (path, what) in enumerate(cols):
                n = picked if what == "picked" else name
                im = Image.open(os.path.join("assets/textures", path % n + ".png")).convert("RGBA")
                sheet.alpha_composite(im.resize((256, 256), Image.NEAREST), (16 + 272 * i, 16 + 300 * row))
                dr.text((24 + 272 * i, 280 + 300 * row), "%s: %s" % (label, what), fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
