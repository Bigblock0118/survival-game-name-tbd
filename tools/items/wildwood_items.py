"""First-draft art for the wildwood's items, recoloured from their nearest
existing relatives (the same voxel renders, so they sit with the rest):

    python3 tools/items/wildwood_items.py

  linden_bast  from elm_bast: paler and creamier, as lime bast is
  beech_nuts   from acorns: a redder, glossier chestnut brown
  plant_beech_mast*  from plant_oak_acorns*: the same redder brown
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")


def recolour(src, dst, mul, lift=0.0):
    im = np.asarray(Image.open(os.path.join(ROOT, src + ".png")).convert("RGBA")).astype(np.float32)
    rgb = im[..., :3] * np.array(mul) + lift
    out = np.dstack([np.clip(rgb, 0, 255), im[..., 3]])
    Image.fromarray(out.astype(np.uint8), "RGBA").save(os.path.join(ROOT, dst + ".png"))


if __name__ == "__main__":
    recolour("items/elm_bast", "items/linden_bast", (1.04, 1.06, 1.02), 14.0)
    recolour("items/acorns", "items/beech_nuts", (1.08, 0.78, 0.66))
    recolour("entities/plant_oak_acorns", "entities/plant_beech_mast", (1.0, 0.74, 0.6))
    for i in (1, 2):
        recolour("entities/plant_oak_acorns_mature_%d" % i, "entities/plant_beech_mast_mature_%d" % i, (1.0, 0.74, 0.6))
    print("wrote wildwood item art")
