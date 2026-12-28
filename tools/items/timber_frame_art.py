"""Art for the framed walls of a timber house (Block, 2026-12-28: a copper age
landmark of pegged frames, cut with copper tools).

Three whole wall blocks: a pegged frame filled with wattle and daub, the same
with two crossed braces, and a frame filled with upright split planks. The
timber is darker than the daub and the boards so the frame reads from across a
valley. The daub and the boards are the game's own faces, so a framed wall sits
beside a daub wall or a plank block without a change of grain.

It writes
  - the block faces `assets/textures/blocks/framed_wall*.png`,
    `framed_braced_wall*.png` and `framed_plank_wall*.png` (64x64, two layouts
    of the side of each, so a long wall doesn't repeat);
  - the three inventory icons in `assets/textures/items/`; and
  - the ground models in `assets/models/voxel_items_timber.json`.
With a second argument it also writes a preview sheet of a wall of each kind.

usage (from the repository root, needs numpy and Pillow):
  python3 tools/items/timber_frame_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for the new images.
"""
import json
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/timber_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args

BLOCK_DIR = "assets/textures/blocks"
ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_timber.json"
OAK = np.array([92, 68, 46], float)
PEG = np.array([174, 146, 104], float)
POST, PLATE, BRACE = 5, 5, 3.6   # half a post and half a rail: two blocks side by side share one


def load(name):
    return np.array(Image.open(os.path.join(BLOCK_DIR, name + ".png")).convert("RGB"), float)


def grain(rnd, n, along, size=64):
    """A tile of hewn oak with its grain along "x" or "y"."""
    img = np.zeros((size, size, 3), float) + OAK
    img *= 1.0 + n.normal(0, 0.025, (size, 1, 1))   # tone from line to line across the grain
    for _ in range(90):
        gy, x0, ln = rnd.randrange(size), rnd.randrange(size), rnd.randrange(6, 30)
        amp = rnd.uniform(-20, -7) if rnd.random() < 0.75 else rnd.uniform(7, 15)
        for x in range(x0, x0 + ln):
            img[gy, x % size] += amp
    img += n.normal(0, 4.0, img.shape)
    return img if along == "x" else np.transpose(img, (1, 0, 2)).copy()


def face(kind, seed, size=64):
    """One side of a framed wall: the filling, the braces over it, the frame over both."""
    rnd = random.Random(seed)
    n = np.random.RandomState(seed)
    if kind == "framed_plank_wall":
        img = np.roll(load("plank_block_top"), seed % 3 * 5, axis=1) * 0.97
    else:
        img = np.roll(load("daub"), (seed * 17 % size, seed * 29 % size), axis=(0, 1)) * 1.08
    timber = np.zeros((size, size), bool)
    wood_x, wood_y = grain(rnd, n, "x"), grain(rnd, n, "y")
    yy, xx = np.mgrid[0:size, 0:size] + 0.5
    if kind == "framed_braced_wall":
        lo, hi = PLATE, size - PLATE
        for x0, x1 in ((POST, size - POST), (size - POST, POST)):
            dx, dy = x1 - x0, hi - lo
            d = np.abs(dy * (xx - x0) - dx * (yy - lo)) / np.hypot(dx, dy)
            brace = d <= BRACE
            img[(d > BRACE) & (d <= BRACE + 1.4)] *= 0.72   # the shadow along its edges
            img[brace] = wood_y[brace] * 1.04
            timber |= brace
    frame_y = (xx < POST) | (xx > size - POST)
    frame_x = (yy < PLATE) | (yy > size - PLATE)
    shade = ((yy > PLATE) & (yy < PLATE + 2)) | ((xx > POST) & (xx < POST + 2))
    img[shade & ~frame_x & ~frame_y] *= 0.70   # the filling sits back from the frame
    img[frame_y] = wood_y[frame_y]
    img[frame_x] = wood_x[frame_x]
    img[PLATE - 1, POST:size - POST] *= 0.78   # the joint lines where rail meets post
    img[size - PLATE, POST:size - POST] *= 0.78
    img[PLATE:size - PLATE, POST - 1] *= 0.78
    img[PLATE:size - PLATE, size - POST] *= 0.78
    for px in (POST + 3, size - POST - 5):   # a peg through each joint
        for py in (1, size - 4):
            img[py - 1:py + 3, px - 1:px + 3] = OAK * 0.55
            img[py:py + 2, px:px + 2] = PEG
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")


KINDS = ["framed_wall", "framed_braced_wall", "framed_plank_wall"]

# Model colours (sRGB), after the faces.
WOOD = (96, 72, 50)
DAUB = (168, 142, 106)
BOARD = (152, 128, 92)
PALE = (174, 146, 104)


def model(kind):
    fill = BOARD if kind == "framed_plank_wall" else DAUB
    b = [[1.0, 0.0, 1.0, 35.0, 36.0, 35.0, fill]]
    for x0 in (0.0, 31.0):
        for z0 in (0.0, 31.0):
            b.append([x0, 0.0, z0, x0 + 5.0, 36.0, z0 + 5.0, WOOD])   # corner posts
    for y0 in (0.0, 31.0):
        for z0 in (0.0, 33.0):
            b.append([5.0, y0, z0, 31.0, y0 + 5.0, z0 + 3.0, WOOD])   # rails, front and back
        for x0 in (0.0, 33.0):
            b.append([x0, y0, 5.0, x0 + 3.0, y0 + 5.0, 31.0, WOOD])   # and sides
    if kind == "framed_braced_wall":
        for i in range(9):   # stepped braces on the two faces the icon shows
            x, y = 5.0 + i * 2.9, 5.0 + i * 2.9
            for yy in (y, 31.0 - (y - 5.0) - 2.9):
                b.append([x, yy, 35.0, x + 2.9, yy + 2.9, 35.8, WOOD])
                b.append([35.0, yy, x, 35.8, yy + 2.9, x + 2.9, WOOD])
    if kind == "framed_plank_wall":
        for i in range(1, 5):   # the joints between the upright boards
            at = 5.0 + i * 5.2
            b.append([at, 5.0, 35.0, at + 0.6, 31.0, 35.3, (96, 78, 58)])
            b.append([35.0, 5.0, at, 35.3, 31.0, at + 0.6, (96, 78, 58)])
    for y in (1.5, 32.5):
        b.append([2.0, y, 36.0, 3.6, y + 1.6, 36.6, PALE])
        b.append([36.0, y, 2.0, 36.6, y + 1.6, 3.6, PALE])
    return b


def finish(boxes, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
    return [[round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
             round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(b[6]) for b in boxes]


def main():
    faces = {}
    for i, kind in enumerate(KINDS):
        for j, suffix in enumerate(("", "_b")):
            faces[kind + suffix] = face(kind, 4 + i * 7 + j * 3)
            faces[kind + suffix].save(os.path.join(BLOCK_DIR, kind + suffix + ".png"))
    # The top of a framed wall shows the plate: the plain frame round daub.
    face("framed_wall", 41).save(os.path.join(BLOCK_DIR, "framed_wall_top.png"))
    print("wrote block faces")
    icons = {}
    for kind in KINDS:
        icons[kind] = pv.render([(b[:6], b[6]) for b in model(kind)])
        icons[kind].save(os.path.join(ICON_DIR, kind + ".png"))
    out = {"_about": "Ground models of the framed walls (tools/items/timber_frame_art.py)."}
    for kind in KINDS:
        out[kind] = finish(model(kind))
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print("wrote icons and", len(KINDS), "ground models")
    if SHEET:
        sheet = Image.new("RGB", (3 * 3 * 128 + 4 * 16, 2 * 128 + 256 + 72), (44, 38, 34))
        d = ImageDraw.Draw(sheet)
        for i, kind in enumerate(KINDS):
            x = 16 + i * (3 * 128 + 16)
            for cx in range(3):
                for cy in range(2):
                    f = faces[kind + ("_b" if (cx + cy) % 2 else "")]
                    sheet.paste(f.resize((128, 128), Image.NEAREST), (x + cx * 128, 8 + cy * 128))
            ic = icons[kind].resize((200, 200), Image.NEAREST).convert("RGBA")
            sheet.paste(ic, (x + 92, 2 * 128 + 24), ic)
            d.text((x, 2 * 128 + 256 + 40), kind.replace("_", " "), fill=(230, 226, 214))
        sheet.save(SHEET)


main()
