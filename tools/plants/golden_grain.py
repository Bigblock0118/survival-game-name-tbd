"""A little more golden ripe grain (Block, question 1422, 2026-12-21).

The ripe wild einkorn and barley models (assets/models/voxel_scenes.json, made
by scenes_voxel.py in the art generator) had pale straw stems, cream awns and
tan ears, so ripe grain stood out too little from the meadow.  This moves
their colours toward warm gold, cell by cell (the shapes stay as they are).
The same colours are in scenes_voxel.py's cereal() so a regeneration agrees.
Only the four ripe models are touched, and a model already golden is left.

Run from the repository root, then rebake the far sprites:
    python3 tools/plants/golden_grain.py
    python3 tools/plants/far_sprites.py wild_einkorn,wild_barley
"""
import json

PATH = "assets/models/voxel_scenes.json"
KEYS = ["plant.wild_%s_ripe_%d" % (k, v) for k in ("einkorn", "barley") for v in (1, 2)]
GOLD = {
    # stems
    (206, 182, 112): (222, 186, 86), (192, 166, 98): (208, 170, 72), (218, 196, 128): (234, 200, 104),
    # dry leaves
    (168, 160, 92): (184, 166, 80), (150, 146, 80): (164, 148, 68), (182, 170, 104): (198, 178, 90),
    # awns
    (226, 212, 160): (240, 212, 124),
    # barley ears
    (222, 198, 126): (238, 204, 108), (208, 182, 110): (224, 188, 90), (232, 210, 140): (246, 218, 126),
    # einkorn ears
    (196, 150, 96): (216, 160, 80), (182, 136, 84): (200, 144, 68), (210, 164, 108): (228, 176, 92),
}

d = json.load(open(PATH))
n = 0
for k in KEYS:
    for part in d[k]["parts"].values():
        for c in part["c"]:
            g = GOLD.get((c[3], c[4], c[5]))
            if g:
                c[3], c[4], c[5] = g
                n += 1
json.dump(d, open(PATH, "w"), separators=(",", ":"))
print("recoloured", n, "cells in", len(KEYS), "models")
