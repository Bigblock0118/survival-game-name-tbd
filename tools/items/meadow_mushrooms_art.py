"""Art for the mushroom follow-ups (Block, questions 2025 and 2029): the
picked puffball and parasol, raw and cooked, and the dried cep, chanterelle
and morel that come off a drying rack.

Drawn in the fine block-built style of the mushroom art Block approved in
Codex's pull request 630 (cells of 6 mm, 1.6 times life size on the ground,
cooked ones shrunk, slumped and browned the same way), so all the picked
mushrooms look like one set.

From each model this script writes
  - the 64x64 inventory icon, `assets/textures/items/<id>.png`, the exposed
    cell faces drawn from above at three quarters, and
  - the ground model, an entry of `assets/models/voxel_items_fungi.json`
    (boxes in metres, centred on x and z, base at y = 0; one entry a line).
With a third argument it also writes a preview sheet with the world stands
(tools/plants/meadow_mushroom_models.py).

usage (from the repository root, needs numpy and Pillow):
  python3 -I tools/items/meadow_mushrooms_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "plants"))
import meadow_mushroom_models as mm   # noqa: E402

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_fungi.json"
SCALE = 1.6   # picked mushrooms are drawn bigger than life, as in pull request 630
V = mm.V


def cooked(col):
    """Browned in the heat (the same step as pull request 630's)."""
    r, g, b = col
    m = (r + g + b) / 765.0
    base = (112 * (0.5 + 0.5 * m), 70 * (0.5 + 0.5 * m), 36 * (0.5 + 0.5 * m))
    return tuple(round(a * 0.30 + c * 0.70) for a, c in zip(col, base))


def on_side(cells):
    """Lying on its side, the stem toward the viewer's right, base at y = 0."""
    out = {(-y, x, z): c for (x, y, z), c in cells.items()}
    lo = min(k[1] for k in out)
    return {(k[0], k[1] - lo, k[2]): c for k, c in out.items()}


def quantize(cells, n=32):
    """At most n colours: VoxelItems makes one surface per colour (256 at most)."""
    keys = list(cells)
    im = Image.new("RGB", (len(keys), 1))
    im.putdata([tuple(cells[k]) for k in keys])
    pal = im.quantize(colors=n, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    return {k: c for k, c in zip(keys, pal.getdata())}


# --- the picked mushrooms -------------------------------------------------------------

def puffball_item():
    g = mm.body("puffball", 1.15, 4301)
    return quantize(g.c)


def parasol_item():
    """The cap, with the stem twisted off short (it is tough and woody)."""
    g = mm.Grid(V, 4302)
    rng = random.Random(4302)
    mm.parasol_body(g, 0, 0, 0.72, rng)
    cut = round(max(k[1] for k in g.c) * 0.55)
    cells = {(x, y - cut, z): c for (x, y, z), c in g.c.items() if y >= cut}
    return quantize(on_side(cells))


# --- dried ----------------------------------------------------------------------------

def dried_cep():
    """Three slices cut down through cap and stem, shrunk and leathery."""
    rng = random.Random(4311)
    cells = {}
    edge, flesh, pores, stem = (112, 72, 42), (204, 178, 128), (180, 160, 92), (190, 166, 118)
    for n, (ox, oz, flip) in enumerate([(0, 0, False), (6, 9, True), (-5, 16, False)]):
        w, ch, sh, sw = 9 - n, 4, 7 - n, 3
        for x in range(-w, w + 1):
            for y in range(sh + ch + 1):
                in_stem = y < sh and abs(x) <= sw - (1 if y > sh - 2 else 0)
                q = abs(x) / w
                in_cap = sh <= y <= sh + round(ch * (1 - q * q) ** 0.5) and q <= 1.0
                if not (in_stem or in_cap):
                    continue
                if in_cap:
                    top = sh + round(ch * (1 - q * q) ** 0.5)
                    col = edge if y == top or q > 0.9 else (pores if y == sh else flesh)
                else:
                    col = stem
                xx = -x if flip else x
                cells[(ox + xx, 0, oz + y)] = mm.tint(col, rng.choice([-6, -2, 0, 3, 6]))
                if rng.random() < 0.25 and in_cap and col == flesh:
                    cells[(ox + xx, 1, oz + y)] = mm.tint(flesh, -14)   # puckered as it dried
    return quantize(cells)


def dried_chanterelle():
    """A few small funnels, shrivelled and darkened to deep ochre."""
    rng = random.Random(4312)
    cells = {}
    dark, ochre, ridge = (150, 96, 28), (190, 128, 40), (170, 110, 32)
    for ox, oz, r in [(0, 0, 4.2), (8, 4, 3.4), (2, 9, 3.0)]:
        for y in range(6):
            t = y / 5
            rr = max(0.8, r * (0.35 + 0.65 * t ** 1.6))
            for x, z, d in mm.circle(rr, ox, oz):
                if y < 5 and d < rr - 1.2 and t > 0.4:
                    continue   # the hollow of the funnel
                a = math.atan2(z - oz, x - ox)
                col = ridge if math.cos(a * 7 + y) > 0.4 else ochre
                if y == 5:
                    col = dark if (x + z) % 3 == 0 else ochre
                cells[(x, y, z)] = mm.tint(col, rng.choice([-6, -2, 0, 4]))
    return quantize(on_side(cells))


def dried_morel():
    """Two morels shrunk to dark, deep-pitted cones."""
    rng = random.Random(4313)
    cells = {}
    ridge, pit, stem = (128, 98, 60), (70, 50, 30), (184, 164, 128)
    for ox, oz, s in [(0, 0, 1.0), (7, 5, 0.8)]:
        h = round(5 * s)
        hh = round(11 * s)
        for y in range(h):
            for x, z, d in mm.circle(1.6 * s, ox, oz):
                cells[(x, y, z)] = mm.tint(stem, rng.choice([-5, 0, 5]))
        for j in range(hh):
            t = j / hh
            rad = max(0.7, 3.0 * s * (0.95 - 0.8 * t ** 1.4))
            for x, z, d in mm.circle(rad, ox, oz):
                if d < rad - 1.0:
                    col = pit
                else:
                    a = math.atan2(z - oz, x - ox)
                    col = ridge if (math.cos(a * 5 + j * 0.9) > 0.1 or j % 3 == 0) else pit
                cells[(x, h + j, z)] = mm.tint(col, rng.choice([-5, 0, 5]))
    return quantize(on_side(cells))


# --- output ---------------------------------------------------------------------------

def boxes_of(cells, cook=False):
    """Runs of same-coloured cells along x, as boxes in metres, centred, base at 0."""
    rows = {}
    for (x, y, z), c in cells.items():
        rows.setdefault((y, z), []).append((x, cooked(c) if cook else tuple(c)))
    s = V * SCALE * (0.88 if cook else 1.0)
    yk = 0.85 if cook else 1.0
    boxes = []
    for (y, z), xs in sorted(rows.items()):
        xs.sort()
        start, prev, col = xs[0][0], xs[0][0], xs[0][1]
        for x, c in xs[1:] + [(None, None)]:
            if x is not None and x == prev + 1 and c == col:
                prev = x
                continue
            boxes.append([start * s, y * s * yk, z * s, (prev + 1) * s, (y + 1) * s * yk, (z + 1) * s] + list(col))
            if x is not None:
                start, prev, col = x, x, c
    cx = (min(b[0] for b in boxes) + max(b[3] for b in boxes)) / 2
    cz = (min(b[2] for b in boxes) + max(b[5] for b in boxes)) / 2
    lo = min(b[1] for b in boxes)
    return [[round(b[0] - cx, 4), round(b[1] - lo, 4), round(b[2] - cz, 4), round(b[3] - cx, 4), round(b[4] - lo, 4), round(b[5] - cz, 4)] + [int(q) for q in b[6:]] for b in boxes]


def icon(cells, cook=False, size=64, big=256, fit=0.9):
    """The exposed faces from above at three quarters, drawn big and boxed down."""
    th, ph = math.radians(38), math.radians(28)
    view = np.array([math.sin(th) * math.cos(ph), math.sin(ph), math.cos(th) * math.cos(ph)])
    right = np.array([math.cos(th), 0.0, -math.sin(th)])
    up = np.cross(view, right)
    k = np.array([1.0, 0.85 if cook else 1.0, 1.0])
    pts = np.array(list(cells), dtype=float)
    corners = np.concatenate([(pts + np.array([a, b, c])) * k for a in (0, 1) for b in (0, 1) for c in (0, 1)])
    X = corners @ right
    Y = corners @ up
    sc = min(big * fit / np.ptp(X), big * fit / np.ptp(Y)) * (0.88 if cook else 1.0)
    ox = big / 2 - (X.max() + X.min()) * 0.5 * sc
    oy = big / 2 + (Y.max() + Y.min()) * 0.5 * sc
    shade = (0.80, 1.0, 0.89)
    faces = []
    for key, c in cells.items():
        for a in range(3):
            for s in (1, -1):
                n = list(key)
                n[a] += s
                if tuple(n) in cells or np.eye(3)[a][a] * s * view[a] <= 0:
                    continue
                p = np.array(key, dtype=float)
                if s > 0:
                    p[a] += 1
                ax = [i for i in range(3) if i != a]
                u, w = np.eye(3)[ax[0]], np.eye(3)[ax[1]]
                verts = [q * k for q in (p, p + u, p + u + w, p + w)]
                col = cooked(c) if cook else c
                col = tuple(int(q * shade[a]) for q in col) + (255,)
                faces.append(((sum(verts) / 4) @ view, [(q @ right * sc + ox, -(q @ up) * sc + oy) for q in verts], col))
    im = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for _, poly, col in sorted(faces, key=lambda f: f[0]):
        d.polygon(poly, fill=col)
    return im if size == big else im.resize((size, size), Image.Resampling.BOX)


def items():
    """id -> (cells, cooked?)"""
    puff = puffball_item()
    par = parasol_item()
    return {
        "puffball": (puff, False), "puffball_cooked": (puff, True),
        "parasol": (par, False), "parasol_cooked": (par, True),
        "cep_dried": (dried_cep(), False),
        "chanterelle_dried": (dried_chanterelle(), False),
        "morel_dried": (dried_morel(), False),
    }


def main():
    sheet = sys.argv[1] if len(sys.argv) > 1 else None
    all_items = items()
    os.makedirs(ICON_DIR, exist_ok=True)
    icons = {}
    data = {"_about": "Box models in voxel_items.json's format, merged over it by VoxelItems: the puffball and parasol, raw and cooked, and the dried cep, chanterelle and morel (Block, questions 2025 and 2029). Made by tools/items/meadow_mushrooms_art.py; regenerate, don't hand-edit."}
    for name, (cells, cook) in all_items.items():
        icons[name] = icon(cells, cook)
        icons[name].save(os.path.join(ICON_DIR, name + ".png"))
        data[name] = boxes_of(cells, cook)
    with open(BOX_FILE, "w") as f:
        f.write("{\n")
        keys = list(data)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    print("wrote %d icons and ground models" % len(all_items))
    if sheet:
        preview(all_items, sheet)


def preview(all_items, path):
    font = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
    W, H = 1720, 980
    im = Image.new("RGB", (W, H), "#535c48")
    d = ImageDraw.Draw(im)
    d.text((24, 14), "Stone and Embers · meadow mushrooms and dried mushrooms", font=ImageFont.truetype(font, 32), fill="#f4f4e8")
    d.text((24, 56), "In the style of the approved mushroom set (pull request 630) · cells of 6 mm", font=ImageFont.truetype(font, 18), fill="#dfe0d0")
    stands = [("Puffball, stand 1", mm.puffball("fruiting", 1)), ("Puffball, stand 2", mm.puffball("fruiting", 2)),
              ("Parasol, stand 1", mm.parasol("fruiting", 1)), ("Parasol, stand 2", mm.parasol("fruiting", 2))]
    for i, (label, g) in enumerate(stands):
        x = 24 + i * 420
        d.rounded_rectangle((x, 92, x + 404, 520), 10, fill="#626b55")
        pic = icon(g.c, size=400, big=400, fit=0.92)
        im.paste(pic, (x + 2, 100), pic)
        d.text((x + 12, 494), label, font=ImageFont.truetype(font, 18), fill="#f4f4e8")
    names = {"puffball": "Puffball", "puffball_cooked": "Cooked puffball", "parasol": "Parasol", "parasol_cooked": "Cooked parasol",
             "cep_dried": "Dried cep", "chanterelle_dried": "Dried chanterelle", "morel_dried": "Dried morel"}
    for i, (name, (cells, cook)) in enumerate(all_items.items()):
        x = 24 + i * 240
        d.rounded_rectangle((x, 540, x + 228, 960), 10, fill="#626b55")
        big = icon(cells, cook, size=210, big=420)
        im.paste(big, (x + 9, 556), big)
        small = icon(cells, cook).resize((128, 128), Image.Resampling.NEAREST)
        im.paste(small, (x + 50, 780), small)
        d.text((x + 12, 924), names[name], font=ImageFont.truetype(font, 17), fill="#f4f4e8")
    d.text((24 + 4 * 240, 556 + 0), "", fill="#f4f4e8")
    im.save(path)


if __name__ == "__main__":
    main()
