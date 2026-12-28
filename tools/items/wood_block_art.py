"""Neutral grain pictures for the wooden building blocks (Block, 2026-12-28: "all
wood building materials should have color and texture to match the tree they
come from").

Each wooden block face already has an approved picture (planks, hewn log,
rough log; their own art scripts). A wood's block is that picture with the
wood's colour on it, so this script makes colourless copies: every picture is
divided by its own average colour and scaled to a grey that averages 0.80, the
`BlockTextures.WOOD_BASE`, keeping its boards, grain, knots, pegs and bark
marks. The game tints them down to each wood's colour
(`data/textures/wood_blocks.json`, `wood_colours`); oak, tinted that way,
comes out as today's picture.

It writes, into assets/textures/blocks/ (64x64, seamless as the originals):
  wood_plank.png, wood_plank_top.png   from plank_block, plank_block_top
  wood_log.png, wood_log_top.png       from log_block, log_block_top
  wood_rough.png, wood_rough_top.png   from rough_log_block, rough_log_block_top
and copies a neighbour's `.import` for each (importer "image").

usage (repository root, needs numpy and Pillow):  python3 tools/items/wood_block_art.py
Run `godot --headless --path . --import` afterwards.
"""
import os
import shutil

import numpy as np
from PIL import Image

DIR = "assets/textures/blocks"
BASE = 0.80
PAIRS = [("plank_block", "wood_plank"), ("plank_block_top", "wood_plank_top"),
         ("log_block", "wood_log"), ("log_block_top", "wood_log_top"),
         ("rough_log_block", "wood_rough"), ("rough_log_block_top", "wood_rough_top")]


def neutral(src):
    a = np.asarray(Image.open(src).convert("RGBA"), float) / 255.0
    rgb = a[..., :3]
    mean = rgb.reshape(-1, 3).mean(0)
    grey = (rgb / mean) * BASE          # every channel averages BASE
    lum = grey.mean(axis=2, keepdims=True)
    out = np.clip(np.repeat(lum, 3, axis=2), 0.0, 1.0)
    out = out * (BASE / out.reshape(-1, 3).mean(0).mean())   # the clip lost a little: put the average back
    out = np.clip(out, 0.0, 1.0)
    img = np.concatenate([out, a[..., 3:]], axis=2)
    return Image.fromarray((img * 255.0 + 0.5).astype(np.uint8), "RGBA")


def main():
    for src, dst in PAIRS:
        img = neutral(os.path.join(DIR, src + ".png"))
        img.save(os.path.join(DIR, dst + ".png"))
        a = np.asarray(img.convert("RGB"), float) / 255.0
        print(dst, "mean %.3f  p99 %.3f" % (a.mean(), np.percentile(a, 99)))
        imp = os.path.join(DIR, dst + ".png.import")
        if not os.path.exists(imp):
            lines = open(os.path.join(DIR, src + ".png.import")).read().split("\n")
            text = "\n".join(l for l in lines if not l.startswith("uid=")).replace(src, dst)
            open(imp, "w").write(text)


if __name__ == "__main__":
    main()
