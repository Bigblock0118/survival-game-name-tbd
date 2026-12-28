"""Art for the rough log block (Block, 2026-12-28, question 105601: rough parts
that place straight from gathered materials). Three raw timber laid together,
bark still on: darker and lumpier than the hewn log block, with gaps between
the logs, bark ridges, knot stubs and pale cut ends.

It writes
  - the block faces `assets/textures/blocks/rough_log_block.png` (the side) and
    `rough_log_block_top.png` (the top and bottom), 64x64 and seamless;
  - the inventory icon `assets/textures/items/rough_log_block.png`, drawn with
    the art generator's isometric box renderer; and
  - the ground model in `assets/models/voxel_items_rough_log.json` (boxes in
    metres, centred on x and z, base at y = 0).
With a third argument it also writes a preview sheet (the faces and the icon).

usage (from the repository root, needs numpy and Pillow):
  python3 tools/items/rough_log_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project
files). Run `godot --headless --path . --import` afterwards for the new images.
The faces' `.import` files are copied from a neighbour (importer "image").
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
sys.argv = [_args[0], "/tmp/rough_log_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args

BLOCK_DIR = "assets/textures/blocks"
ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_rough_log.json"
BARK = np.array([98, 78, 58], float)
GREYER = np.array([112, 98, 80], float)


def bark_face(seed, rows=3, vertical=False, size=64):
    """A 64 px tile of `rows` bark-covered logs lying side by side, a dark gap between."""
    rnd = random.Random(seed)
    n = np.random.RandomState(seed)
    img = np.zeros((size, size, 3), float)
    rh = size // rows
    for r in range(rows):
        mix = rnd.uniform(0.0, 0.55)
        base = BARK * (1 - mix) + GREYER * mix
        y0, y1 = r * rh, (r + 1) * rh
        for y in range(y0, y1):
            t = (y - y0) / max(1, rh - 1)
            round_shade = 0.62 + 0.62 * np.sin(np.pi * t) ** 0.7   # the log's roundness: lit in the middle
            img[y] = base * round_shade
        for _ in range(26):   # short wavy bark ridges and furrows, along the log
            gy = rnd.randrange(y0 + 2, y1 - 2)
            amp = rnd.uniform(-34, -14) if rnd.random() < 0.7 else rnd.uniform(10, 20)
            x0, ln = rnd.randrange(0, size), rnd.randrange(5, 20)
            for k in range(ln):
                if rnd.random() < 0.92:
                    wob = int(round(1.2 * np.sin((x0 + k) / 3.0 + seed)))
                    yy = min(y1 - 3, max(y0 + 1, gy + wob))
                    img[yy, (x0 + k) % size] += amp
        for _ in range(4):   # a small patch of bark rubbed to paler wood, or a damp dark patch
            px, pl, py = rnd.randrange(0, size), rnd.randrange(3, 8), rnd.randrange(y0 + 3, y1 - 5)
            pale = rnd.random() < 0.3
            for k in range(pl):
                img[py + (k % 2):py + (k % 2) + 2, (px + k) % size] += np.array([36, 30, 20]) if pale else -24
        if rnd.random() < 0.8:   # a knot stub: a short round branch stump
            kx, ky = rnd.randrange(8, size - 8), rnd.randrange(y0 + 5, y1 - 5)
            for dx in range(-3, 4):
                for dy in range(-3, 4):
                    d2 = dx * dx + dy * dy
                    if d2 <= 9:
                        img[ky + dy, (kx + dx) % size] += np.array([-26, -24, -20]) if d2 > 3 else np.array([26, 20, 10])
        img[y1 - 1] = base * 0.26   # the gap between logs: deep shadow
        img[y1 - 2] = img[y1 - 2] * 0.62
        for x in range(size):   # light slivers through the gap, and bark edges that bulge
            if rnd.random() < 0.07:
                img[y1 - 1, x] = np.array([70, 60, 46])
            if rnd.random() < 0.3:
                img[y0, x] -= 18
    img += n.normal(0, 4.6, img.shape)
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    return im.rotate(90) if vertical else im


# Model colours (sRGB).
LOGS = [(92, 72, 54), (84, 66, 49), (100, 80, 60), (88, 70, 52)]
CUT = (176, 146, 102)
RING = (140, 108, 70)
GAP = (50, 40, 30)
HEART = (110, 78, 48)


def log_boxes(x0, x1, y0, y1, z0, z1, c, ends=True):
    """One log lying along x with an eight-sided cross-section (box units), bark on, ring-marked pale cut ends."""
    h, d = y1 - y0, z1 - z0
    ch, cz = h * 0.27, d * 0.27     # how far the corners are drawn in
    out = [
        [x0, y0 + ch, z0, x1, y1 - ch, z1, c],
        [x0, y0, z0 + cz, x1, y0 + ch, z1 - cz, c],
        [x0, y1 - ch, z0 + cz, x1, y1, z1 - cz, c],
    ]
    if ends:
        for xa, xb in ((x0 - 0.5, x0), (x1, x1 + 0.5)):
            out.append([xa, y0 + ch, z0 + 1.0, xb, y1 - ch, z1 - 1.0, CUT])                    # the pale cut face
            out.append([xa, y0 + 1.0, z0 + cz, xb, y0 + ch, z1 - cz, CUT])
            out.append([xa, y1 - ch, z0 + cz, xb, y1 - 1.0, z1 - cz, CUT])
            ring = 0.18 if xa < x0 else 0.0
            sgn = -1.0 if xa < x0 else 1.0
            xr0, xr1 = (xa - 0.3, xa) if xa < x0 else (xb, xb + 0.3)
            out.append([xr0, y0 + h * 0.27, z0 + d * 0.2, xr1, y1 - h * 0.27, z1 - d * 0.2, RING])   # an annual ring
            out.append([xr0 - 0.01 * sgn, y0 + h * 0.38, z0 + d * 0.32, xr1 + 0.3 * sgn, y1 - h * 0.38, z1 - d * 0.32, CUT])
            out.append([xr0 - 0.02 * sgn, y0 + h * 0.45, z0 + d * 0.42, xr1 + 0.5 * sgn, y1 - h * 0.45, z1 - d * 0.42, HEART])
    return out


def rough_log_block():
    """Nine round logs laid along x in three rows of three (the block's shape in game: `rough_log_stack`)."""
    b = []
    rnd = random.Random(4)
    for i in range(3):
        for j in range(3):
            y0, z0 = i * 12.0 + 0.3, j * 12.0 + 0.3
            x0, x1 = rnd.uniform(0.0, 1.4), 40.0 - rnd.uniform(0.0, 1.6)
            b += log_boxes(x0, x1, y0, y0 + 11.4, z0, z0 + 11.4, rnd.choice(LOGS), ends=(j == 0 or True))
    return b


MODELS = {"rough_log_block": rough_log_block()}


def finish(boxes, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
    return [[round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
             round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(b[6]) for b in boxes]


def main():
    out_dir = BLOCK_DIR if not os.environ.get("PREVIEW_ONLY") else "/tmp/rough_log_out"
    icon_dir = ICON_DIR if not os.environ.get("PREVIEW_ONLY") else "/tmp/rough_log_out"
    box_file = BOX_FILE if not os.environ.get("PREVIEW_ONLY") else "/tmp/rough_log_out/voxel_items_rough_log.json"
    os.makedirs(out_dir, exist_ok=True)
    side = bark_face(7)
    top = bark_face(9, rows=2, vertical=True)
    side.save(os.path.join(out_dir, "rough_log_block.png"))
    top.save(os.path.join(out_dir, "rough_log_block_top.png"))
    icons = {}
    for name, boxes in MODELS.items():
        icons[name] = pv.render([(b[:6], b[6]) for b in boxes])
        icons[name].save(os.path.join(icon_dir, name + ".png"))
    out = {"_about": "Ground model of the rough log block (tools/items/rough_log_art.py)."}
    for name, boxes in MODELS.items():
        out[name] = finish(boxes)
    with open(box_file, "w") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))
    print("wrote faces, icon and ground model")
    if SHEET:
        sheet = Image.new("RGBA", (256 * 3 + 40, 300), (44, 38, 34, 255))
        d = ImageDraw.Draw(sheet)
        sheet.alpha_composite(side.resize((256, 256), Image.NEAREST).convert("RGBA"), (10, 8))
        sheet.alpha_composite(top.resize((256, 256), Image.NEAREST).convert("RGBA"), (276, 8))
        sheet.alpha_composite(icons["rough_log_block"].resize((256, 256), Image.NEAREST).convert("RGBA"), (542, 8))
        for i, lab in enumerate(("side", "top", "icon")):
            d.text((14 + i * 266, 272), lab, fill=(230, 226, 214, 255))
        sheet.save(SHEET)


main()
