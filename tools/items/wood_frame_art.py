"""Per-wood faces for the timber house's framed walls (Block, 2026-12-28: "all wood
building materials should have color and texture to match the tree they come from").

A framed wall is a wooden frame round a filling (daub, or upright planks).
Only the wood should change from tree to tree, so this recolours the approved
faces of `tools/items/timber_frame_art.py` pixel by pixel: the frame, its
braces and pegs (found by the same geometry the faces were drawn with) take
the wood's colour; the daub filling stays; on the plank wall the whole face is
wood. The ratio is a wood's plank colour over oak's (`wood_colours` in
data/textures/wood_blocks.json), so oak comes out as it was drawn.

It writes, into assets/textures/blocks/, one strip per wood,
`wood_frame_<wood>.png` (7 tiles of 64x64 side by side: framed_wall,
framed_wall_b, framed_braced_wall, framed_braced_wall_b, framed_plank_wall,
framed_plank_wall_b, and the top of a framed wall), a `.import` copied from a
neighbour, and data/textures/wood_frames.json (the `wood_looks` groups that
point each wood's states at its tiles as "strip#tile").

usage (repository root, needs numpy and Pillow):  python3 tools/items/wood_frame_art.py
Run `godot --headless --path . --import` afterwards.
"""
import json
import os

import numpy as np
from PIL import Image

DIR = "assets/textures/blocks"
SIZE = 64
POST, PLATE, BRACE = 5, 5, 3.6   # as in timber_frame_art.py
TILES = [("framed_wall", ""), ("framed_wall", "_b"), ("framed_braced_wall", ""), ("framed_braced_wall", "_b"),
         ("framed_plank_wall", ""), ("framed_plank_wall", "_b")]
TOP = "framed_wall_top"


def timber_mask(kind):
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] + 0.5
    if kind == "framed_plank_wall":
        return np.ones((SIZE, SIZE), bool)
    mask = (xx < POST) | (xx > SIZE - POST) | (yy < PLATE) | (yy > SIZE - PLATE)
    if kind == "framed_braced_wall":
        lo, hi = PLATE, SIZE - PLATE
        for x0, x1 in ((POST, SIZE - POST), (SIZE - POST, POST)):
            dx, dy = x1 - x0, hi - lo
            d = np.abs(dy * (xx - x0) - dx * (yy - lo)) / np.hypot(dx, dy)
            mask |= d <= BRACE
    return mask


def load(name):
    return np.asarray(Image.open(os.path.join(DIR, name + ".png")).convert("RGB"), float)


def recoloured(img, mask, ratio):
    out = img.copy()
    out[mask] = np.clip(out[mask] * ratio, 0, 255)
    return Image.fromarray(out.astype(np.uint8), "RGB")


def main():
    colours = json.load(open("data/textures/wood_blocks.json"))["wood_colours"]
    oak = np.array(colours["oak"], float)
    base = {}
    for kind, suffix in TILES:
        base[kind + suffix] = (load(kind + suffix), timber_mask(kind))
    base[TOP] = (load(TOP), timber_mask("framed_wall"))
    imp_src = open(os.path.join(DIR, "wood_plank.png.import")).read().split("\n")
    groups = {}
    for wood, col in colours.items():
        if wood.startswith("_"):
            continue
        ratio = np.array(col, float) / oak
        strip = Image.new("RGB", (SIZE * 7, SIZE))
        order = [k + s for k, s in TILES] + [TOP]
        for i, name in enumerate(order):
            img, mask = base[name]
            strip.paste(recoloured(img, mask, ratio), (i * SIZE, 0))
        sname = "wood_frame_" + wood
        strip.save(os.path.join(DIR, sname + ".png"))
        imp = os.path.join(DIR, sname + ".png.import")
        if not os.path.exists(imp):
            text = "\n".join(l for l in imp_src if not l.startswith("uid=")).replace("wood_plank", sname)
            open(imp, "w").write(text)
        for g, tiles in (("framed_wall", (0, 1)), ("framed_braced_wall", (2, 3)), ("framed_plank_wall", (4, 5))):
            groups.setdefault(g, {})[wood] = {"top": [sname + "#6"], "side": [sname + "#%d" % t for t in tiles], "bottom": [sname + "#6"]}
    out = {"_about": "The framed walls of the timber house in every wood (tools/items/wood_frame_art.py writes this file and the strips it names): each wood's frame and braces recoloured, the daub filling kept, the plank wall's boards in the wood. See wood_blocks.json.",
           "wood_looks": {}}
    for g, key in (("framed_wall", "FRAMED_WALL"), ("framed_braced_wall", "FRAMED_BRACED_WALL"), ("framed_plank_wall", "FRAMED_PLANK_WALL")):
        out["wood_looks"][g] = {"types": [key], "top": ["framed_wall_top"], "side": [g], "bottom": ["framed_wall_top"],
                                "faces_by_wood": groups[g]}
    with open("data/textures/wood_frames.json", "w") as f:
        json.dump(out, f, indent="\t")
        f.write("\n")
    print("wrote", len(colours) - 1, "strips")


if __name__ == "__main__":
    main()
