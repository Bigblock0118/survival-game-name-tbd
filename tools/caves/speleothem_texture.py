# Cave formation texture (stalagmites, stalactites; caves, question 663): pale calcite from the limestone side.
# python3 tools/caves/speleothem_texture.py assets/textures/blocks/limestone_side.png assets/textures/blocks/speleothem.png
import sys, random
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
base = Image.open(src).convert("RGB")
W = 64
rnd = random.Random(660)
img = Image.new("RGB", (W, W))
# Calcite: paler and creamier than limestone, soft vertical drip bands (seamless: bands are periodic in x).
import math
phase = [rnd.uniform(0, 6.283) for _ in range(3)]
for y in range(W):
    for x in range(W):
        r, g, b = base.getpixel((x, y))
        l = (r + g + b) / 3.0
        band = 0.5 + 0.5 * math.sin(2 * math.pi * x / W * 4 + phase[0] + 0.6 * math.sin(2 * math.pi * y / W + phase[1]))
        band2 = 0.5 + 0.5 * math.sin(2 * math.pi * x / W * 7 + phase[2])
        t = (l - 128) * 0.35 + (band - 0.5) * 14 + (band2 - 0.5) * 6
        cr = 222 + t
        cg = 210 + t * 0.95
        cb = 184 + t * 0.85
        img.putpixel((x, y), (int(max(0, min(255, cr))), int(max(0, min(255, cg))), int(max(0, min(255, cb)))))
img.save(out)
