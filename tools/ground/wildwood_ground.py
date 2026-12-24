"""The wildwood's forest floor: old, damp leaf litter (64x64 block textures).

    python3 tools/ground/wildwood_ground.py

Dirt with a thin scatter of single fallen leaves drawn over it (asked for by
Kyle, 2026-12-23: "a thin layer of leafs ontop of the dirt"), and the dirt
texture for the block's side with a leaf hanging over the edge here and there.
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


LEAF_TONES = [(133, 92, 48), (118, 78, 42), (150, 108, 58), (104, 66, 38), (141, 84, 44), (92, 62, 36)]


def floor_top(src, seed):
    """Bare dirt with a thin scatter of fallen leaves lying on it (Kyle, 2026-12-23):
    single leaves, each with a midrib and a shadow, and the earth showing between."""
    rng = np.random.default_rng(seed)
    a = load(src) * np.array([0.8, 0.78, 0.76])        # damp, shaded earth
    yy, xx = np.mgrid[0:64, 0:64].astype(np.float32)
    leafy = np.zeros((64, 64), bool)                   # where a leaf lies (not its shadow)
    for _ in range(LEAVES):
        cx, cy = rng.uniform(0, 64, 2)
        ang = rng.uniform(0, np.pi)
        ln, wd = rng.uniform(3.4, 5.4), rng.uniform(1.7, 2.6)
        tone = np.array(LEAF_TONES[rng.integers(len(LEAF_TONES))], np.float32) * rng.uniform(0.74, 0.94)
        ca, sa = np.cos(ang), np.sin(ang)

        def shape(ox, oy):
            dx = (xx - cx - ox + 32) % 64 - 32          # wraps, so the texture tiles
            dy = (yy - cy - oy + 32) % 64 - 32
            u = dx * ca + dy * sa
            v = -dx * sa + dy * ca
            w = wd * (1.0 - (np.abs(u) / ln) ** 1.6)     # pointed at both ends
            return (np.abs(u) < ln) & (np.abs(v) < w), u, v

        shadow, _, _ = shape(1, 1)
        a[shadow] *= 0.72
        leaf, u, v = shape(0, 0)
        a[leaf] = tone
        leafy[leaf] = True
        a[leaf & (np.abs(v) < 0.5)] = tone * 0.8         # midrib
        a[leaf & (v > 0.5)] = tone * 0.93                # one half a shade darker
    return a, leafy


LEAVES = 78


if __name__ == "__main__":
    made = [floor_top("dirt_1", 5), floor_top("dirt_2", 6)]
    tops = [made[0][0], made[1][0]]
    edge_leaf = made[0][1][0]                           # the leaves on the first top's front edge
    save(tops[0], "forest_floor_top_1")
    save(tops[1], "forest_floor_top_2")
    # The side: dirt, with single leaves hanging over its top edge here and there.
    side = load("dirt_1")
    rng = np.random.default_rng(5)
    side[0] = tops[0][0]
    for x in range(64):
        if edge_leaf[x]:
            d = int(rng.integers(1, 3))
            side[:d, x] = tops[0][0, x]
            side[d, x] = side[d, x] * 0.82             # a thin shadow under the leaf
    save(side, "forest_floor_side")
    print("wrote forest floor textures")
