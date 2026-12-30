"""Raw wool in the wild sheep's own red-brown (Block, 2026-12-29: "sheep wool
should match the sheeps color"), as the tufts on the sheep (WoolTufts.LOOSE).

Moves the pale wool of the icon, the ground model and the item's look colour to
the coat's colour; the shapes, the shading and the brown tie stay. Wool already
brown is left. Run from the repository root:  python3 tools/items/wool_colour.py
"""
import re

from PIL import Image

PALE = (214, 200, 172)
COAT = (170, 114, 74)
ICON = "assets/textures/items/raw_wool.png"
MODELS = "assets/models/voxel_items.json"
ITEMS = "data/items.json"

im = Image.open(ICON).convert("RGBA")
px = im.load()
n = 0
for y in range(im.height):
    for x in range(im.width):
        r, g, b, a = px[x, y]
        if a and r - b < 0.36 * r:   # the tie is far redder than the wool
            px[x, y] = tuple(min(255, round(c * k / p)) for c, k, p in zip((r, g, b), COAT, PALE)) + (a,)
            n += 1
if n > 100:   # else it is brown already
    im.save(ICON)

s = open(MODELS).read()
at = re.search(r'"raw_wool":\s*\[.*?\]\s*\]', s, re.S)
new = re.sub(r"214,(\s*)200,(\s*)172", r"%d,\g<1>%d,\g<2>%d" % COAT, at.group(0))
open(MODELS, "w").write(s[:at.start()] + new + s[at.end():])

s = open(ITEMS).read()
i = s.index('"raw_wool": {')
j = s.index('"color": [', i)
k = s.index("]", j)
open(ITEMS, "w").write(s[:j] + '"color": [%s' % ", ".join("%.2f" % (c / 255) for c in COAT) + s[k:])
print("recoloured", n, "icon pixels")
