"""The notched stone axe head (Block, 2026-12-26: "the notched axe head
(which should be part of knapping)"; question 92305).

The head is the old stone axe head's cells (its box model in
`assets/models/voxel_items.json`) with two notches cut into the sides near
the butt, where the binding goes, and the thin tip of the butt knocked off,
so it reads like the knapping outline (`axe_head` in `data/recipes.json`):
a wide blade, a waist, a short butt.

It writes
  - the 64x64 inventory icon, `assets/textures/items/stone_axe_head.png`,
    the exposed cell faces drawn from above with a soft shadow, and
  - the ground model, the `stone_axe_head` entry of
    `assets/models/voxel_items_tools.json` (boxes in metres, the old head's
    own frame; VoxelItems merges it over voxel_items.json).
With an argument it also writes a before and after preview sheet there,
reading the old icon from git (`git show <rev>:<icon>`, default origin/main).

usage (from the repository root, needs numpy and Pillow):
  python3 -I tools/items/notched_axe_head_art.py [SHEET.png [REV]]
Run `godot --headless --path . --import` afterwards.
"""
import io
import json
import math
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OLD_BOXES = "assets/models/voxel_items.json"
ICON = "assets/textures/items/stone_axe_head.png"
BOX_FILE = "assets/models/voxel_items_tools.json"
CELL = 0.01   # the old head's cells are 1 cm
NOTCH_X = 1   # the column the notches are cut in (the butt is toward +x)
NOTCH_ROWS = (1, 2, 6, 7)   # two cells deep on each side
BUTT_END = 4   # columns from here on (the thin tip) are knocked off
VIEW = (-25.0, 50.0)
# The axe_head knapping outline with its notches (pull request 923), drawn on the sheet.
NOTCHED_PATTERN = ["........", ".######.", ".######.", "..####..", "..####..", "...##...", "..####..", "........"]   # degrees round and up: both notches show


def old_cells():
    """(x, y, z) in cells -> colour, from the old box model."""
    boxes = json.load(open(OLD_BOXES))["stone_axe_head"]
    cells = {}
    for x0, y0, z0, x1, y1, z1, r, g, b in boxes:
        for i in range(round(x0 / CELL), round(x1 / CELL)):
            cells[(i, round(y0 / CELL), round((z0 + 0.045) / CELL))] = (r, g, b)
    return cells


def notched(cells):
    return {k: c for k, c in cells.items() if k[0] < BUTT_END and not (k[0] == NOTCH_X and k[2] in NOTCH_ROWS)}


def boxes_of(cells):
    """Runs of same-coloured cells along x, as boxes in metres, in the old frame."""
    rows = {}
    for (x, y, z), c in cells.items():
        rows.setdefault((y, z), []).append((x, tuple(c)))
    boxes = []
    for (y, z), xs in sorted(rows.items()):
        xs.sort()
        start, prev, col = xs[0][0], xs[0][0], xs[0][1]
        for x, c in xs[1:] + [(None, None)]:
            if x is not None and x == prev + 1 and c == col:
                prev = x
                continue
            boxes.append([round(start * CELL, 4), round(y * CELL, 4), round(z * CELL - 0.045, 4),
                round((prev + 1) * CELL, 4), round((y + 1) * CELL, 4), round((z + 1) * CELL - 0.045, 4)] + list(col))
            if x is not None:
                start, prev, col = x, x, c
    return boxes


def icon(cells, view=VIEW, size=64, big=256, fit=0.86):
    """The exposed faces drawn big, a soft shadow under them, boxed down."""
    th, ph = math.radians(view[0]), math.radians(view[1])
    eye = np.array([math.sin(th) * math.cos(ph), math.sin(ph), math.cos(th) * math.cos(ph)])
    right = np.array([math.cos(th), 0.0, -math.sin(th)])
    up = np.cross(eye, right)
    pts = np.array(list(cells), dtype=float)
    corners = np.concatenate([pts + np.array([a, b, c]) for a in (0, 1) for b in (0, 1) for c in (0, 1)])
    sx, sy = corners @ right, corners @ up
    sc = min(big * fit / np.ptp(sx), big * fit / np.ptp(sy))
    ox = big / 2 - (sx.max() + sx.min()) * 0.5 * sc
    oy = big / 2 + (sy.max() + sy.min()) * 0.5 * sc - big * 0.03
    shade = (0.78, 1.0, 0.88)
    faces = []
    for key, c in cells.items():
        for a in range(3):
            for s in (1, -1):
                n = list(key)
                n[a] += s
                if tuple(n) in cells or s * eye[a] <= 0:
                    continue
                p = np.array(key, dtype=float)
                if s > 0:
                    p[a] += 1
                ax = [i for i in range(3) if i != a]
                u, w = np.eye(3)[ax[0]], np.eye(3)[ax[1]]
                verts = [p, p + u, p + u + w, p + w]
                col = tuple(int(q * shade[a]) for q in c) + (255,)
                faces.append(((sum(verts) / 4) @ eye, [(q @ right * sc + ox, -(q @ up) * sc + oy) for q in verts], col))
    im = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for _, poly, col in sorted(faces, key=lambda f: f[0]):
        d.polygon(poly, fill=col)
    shadow = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    shadow.putalpha(im.getchannel("A").point(lambda v: 90 if v else 0))
    shadow = shadow.filter(ImageFilter.GaussianBlur(6))
    out = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    out.alpha_composite(shadow, (6, 10))
    out.alpha_composite(im)
    return out.resize((size, size), Image.Resampling.BOX)


def top(cells, px=24):
    """The model seen from straight above, a cell to `px` pixels (the ground model's outline)."""
    xs = [k[0] for k in cells]
    zs = [k[2] for k in cells]
    w, h = (max(xs) - min(xs) + 1) * px, (max(zs) - min(zs) + 1) * px
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for (x, y, z), c in sorted(cells.items(), key=lambda kv: kv[0][1]):
        sh = 1.0 if y > 0 else 0.8
        d.rectangle([(x - min(xs)) * px, (z - min(zs)) * px, (x - min(xs) + 1) * px - 1, (z - min(zs) + 1) * px - 1],
            fill=tuple(int(q * sh) for q in c) + (255,))
    return im


def preview(path, rev):
    old_icon = Image.open(io.BytesIO(subprocess.run(["git", "show", "%s:%s" % (rev, ICON)], capture_output=True, check=True).stdout)).convert("RGBA")
    cells = old_cells()
    new = notched(cells)
    tiles = [("Icon now", old_icon), ("Notched icon", icon(new))]
    sheet = Image.new("RGBA", (1100, 640), (52, 48, 44, 255))
    d = ImageDraw.Draw(sheet)
    for i, (label, im) in enumerate(tiles):
        x = 40 + i * 300
        d.text((x, 20), label, fill=(235, 228, 214, 255))
        sheet.alpha_composite(im.resize((256, 256), Image.Resampling.NEAREST), (x, 44))
        sheet.alpha_composite(im, (x + 96, 312))
        d.text((x + 70, 384), "actual size (64 px)", fill=(180, 172, 160, 255))
    d.text((640, 20), "Ground model from above: now / notched", fill=(235, 228, 214, 255))
    for j, cs in enumerate((cells, new)):
        sheet.alpha_composite(top(cs), (640, 44 + j * 240))
    d.text((40, 440), "Knapping outline (axe_head): blade up, notches at the waist, butt below", fill=(235, 228, 214, 255))
    pattern = NOTCHED_PATTERN
    for r, row in enumerate(pattern):
        for c, ch in enumerate(row):
            if ch == "#":
                d.rectangle([40 + c * 20, 464 + r * 20, 57 + c * 20, 481 + r * 20], fill=(170, 164, 160, 255))
    sheet.save(path)


def main():
    new = notched(old_cells())
    icon(new).save(ICON)
    data = {"_about": "Box models in voxel_items.json's format, merged over it by VoxelItems (one entry a line): "
        "the notched stone axe head (question 92305). Made by tools/items/notched_axe_head_art.py; regenerate, don't hand-edit.",
        "stone_axe_head": boxes_of(new)}
    keys = list(data)
    with open(BOX_FILE, "w") as f:
        f.write("{\n")
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    if len(sys.argv) > 1:
        preview(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "origin/main")


if __name__ == "__main__":
    main()
