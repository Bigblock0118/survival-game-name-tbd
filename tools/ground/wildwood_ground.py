"""The wildwood's forest floor: old, damp leaf litter (64x64 block textures).

    python3 tools/ground/wildwood_ground.py

Made from the leaf-litter bedding textures (darker, browner and quieter, as
litter lies once it has wintered) and the dirt texture for the block's side.
Writes assets/textures/blocks/forest_floor_top_{1,2}.png and forest_floor_side.png.
"""
import os

import numpy as np
from PIL import Image

BLOCKS = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "blocks")


def load(name):
    return np.asarray(Image.open(os.path.join(BLOCKS, name + ".png")).convert("RGB")).astype(np.float32)


def save(arr, name):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(BLOCKS, name + ".png"))


def floor_top(src):
    a = load(src)
    mean = a.mean(axis=(0, 1))
    a = mean + (a - mean) * 0.6                       # quieter
    a = a * np.array([0.5, 0.47, 0.46])                # darker and less yellow
    earth = np.array([70.0, 54.0, 40.0])
    return a * 0.7 + earth * 0.3


if __name__ == "__main__":
    tops = [floor_top("leaf_litter_1"), floor_top("leaf_litter_2")]
    save(tops[0], "forest_floor_top_1")
    save(tops[1], "forest_floor_top_2")
    # The side: dirt, with the litter lapping raggedly over its top edge.
    side = load("dirt_1")
    rng = np.random.default_rng(5)
    depth = 5
    for x in range(64):
        depth = int(np.clip(depth + rng.integers(-1, 2), 3, 8))
        side[:depth, x] = tops[0][:depth, x]
        side[depth, x] = side[depth, x] * 0.8          # a thin shadow under the litter
    save(side, "forest_floor_side")
    print("wrote forest floor textures")
