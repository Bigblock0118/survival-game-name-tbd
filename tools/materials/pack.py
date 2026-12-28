"""Turn a Material Maker export into a game block face (trial, Block, 2026-12-28).

Material Maker 1.8 writes NAME_albedo.png and NAME_heightmap.png at 256 px.
This scales both to 64 px and puts the height in the alpha channel (255 the
block's outer surface), the format the block shader reads.

Export first, from a Material Maker install (or its source with Godot):
  material_maker --export-material --target "Godot/Godot 4 Standard" -o OUT tools/materials/NAME.ptex
usage: python3 -I tools/materials/pack.py OUT/NAME FACE.png"""
import sys

import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
rgb = np.asarray(Image.open(src + "_albedo.png").convert("RGB").resize((64, 64), Image.BOX), float)
h = np.asarray(Image.open(src + "_heightmap.png").resize((64, 64), Image.BOX), float)
if h.ndim == 3:
    h = h[..., 0]
h = h / (65535.0 if h.max() > 255 else 255.0)
alpha = 110 + 145 * (h - h.min()) / max(h.max() - h.min(), 1e-6)
blur = sum(np.roll(rgb, (y, x), (0, 1)) for y in (-1, 0, 1) for x in (-1, 0, 1)) / 9
rgb = np.clip(rgb + 0.35 * (rgb - blur), 12, 243)
Image.fromarray(np.dstack([rgb, alpha]).round().astype(np.uint8), "RGBA").save(dst)
