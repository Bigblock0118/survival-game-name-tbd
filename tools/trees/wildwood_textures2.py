"""Bark, leaf, leaf-card and end-grain textures for the wildwood's other trees
(asked for by Kyle, 2026-12-23): ash, maple, hornbeam, crab apple and wild
cherry, 64x64 like the other tree textures.

    python3 tools/trees/wildwood_textures2.py

Writes assets/textures/entities/{bark,leaves,card,endgrain}_<species>.png.
Fixed seeds, so a run gives the same files.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw

from wildwood_textures import OUT, S, save, tile_noise

SPECIES = {
    # bark: base colour and pattern; leaf: outline kind, size in px, green; wood: end grain colour, ring darkness, heart
    "ash": {"seed": 51, "bark": (112, 110, 100), "pattern": "net", "leaf": "lance", "leaf_px": 2.9, "green": (66, 104, 46),
            "shade": (26, 40, 20), "count": 330, "twig": (92, 92, 80), "wood": (222, 204, 166), "ring": 22.0, "heart": 0.0},
    "maple": {"seed": 61, "bark": (104, 94, 80), "pattern": "plates", "leaf": "lobed", "leaf_px": 3.9, "green": (72, 112, 44),
              "shade": (26, 40, 18), "count": 300, "twig": (86, 66, 48), "wood": (228, 208, 172), "ring": 9.0, "heart": 0.0},
    "hornbeam": {"seed": 71, "bark": (92, 94, 90), "pattern": "flutes", "leaf": "toothed", "leaf_px": 2.8, "green": (62, 100, 40),
                 "shade": (22, 36, 18), "count": 430, "twig": (66, 58, 48), "wood": (224, 214, 190), "ring": 7.0, "heart": 0.0},
    "crab_apple": {"seed": 81, "bark": (96, 82, 68), "pattern": "scales", "leaf": "round", "leaf_px": 2.6, "green": (74, 106, 50),
                   "shade": (28, 40, 22), "count": 380, "twig": (82, 62, 50), "wood": (200, 156, 122), "ring": 12.0, "heart": 26.0},
    "wild_cherry": {"seed": 91, "bark": (116, 70, 56), "pattern": "bands", "leaf": "long", "leaf_px": 3.4, "green": (58, 98, 40),
                    "shade": (24, 38, 18), "count": 340, "twig": (104, 60, 46), "wood": (204, 146, 104), "ring": 14.0, "heart": 14.0},
}


def bark(name, p):
    rng = np.random.default_rng(p["seed"])
    r = random.Random(p["seed"] + 1)
    img = np.zeros((S, S, 3), np.float32) + np.array(p["bark"], np.float32)
    img *= (0.88 + 0.24 * tile_noise(rng, 7, 2.2))[..., None]
    kind = p["pattern"]
    if kind == "net":
        # Ash: ridges that cross into a net of long diamonds.
        for lean in (0.33, -0.33):
            for i in range(9):
                x = i * S / 9.0 + r.uniform(-1.5, 1.5)
                for y in range(S):
                    xi = int(round(x + lean * y + math.sin(y * 0.4 + i) * 0.8)) % S
                    img[y, xi] -= 30.0
                    img[y, (xi + 1) % S] += 8.0
    elif kind == "plates":
        # Maple: shallow fissures between long flat plates.
        for _ in range(13):
            x = r.uniform(0, S)
            y0 = r.randrange(S)
            length = r.randrange(14, 34)
            for k in range(length):
                x += r.uniform(-0.3, 0.3)
                edge = math.sin(math.pi * (k + 0.5) / length)
                img[(y0 + k) % S, int(round(x)) % S] -= 28.0 * edge
        for _ in range(16):   # cross cracks at the plates' ends
            y = r.randrange(S)
            x0 = r.randrange(S)
            for k in range(r.randrange(2, 5)):
                img[y, (x0 + k) % S] -= 16.0
    elif kind == "flutes":
        # Hornbeam: smooth grey, fluted, with pale and dark streaks running up it.
        streak = tile_noise(rng, 9, 1.2).mean(axis=0)
        for x in range(S):
            img[:, x] *= 0.84 + 0.36 * streak[x]
        for _ in range(7):
            x = r.randrange(S)
            for y in range(S):
                img[y, (x + int(round(math.sin(y * 0.2) * 1.2))) % S] += 16.0
    elif kind == "scales":
        # Crab apple: small flaking scales, their lower edges dark.
        for _ in range(70):
            x0 = r.randrange(S)
            y0 = r.randrange(S)
            w = r.randrange(3, 7)
            h = r.randrange(3, 6)
            lift = r.uniform(-8, 10)
            for dy in range(h):
                for dx in range(w):
                    img[(y0 + dy) % S, (x0 + dx) % S] += lift
            for dx in range(w):
                img[(y0 + h) % S, (x0 + dx) % S] -= 26.0
            for dy in range(h):
                img[(y0 + dy) % S, (x0 + w) % S] -= 12.0
    elif kind == "bands":
        # Wild cherry: glossy red-brown bark ringed with pale lenticel bands.
        for _ in range(30):
            y = r.randrange(S)
            x0 = r.randrange(S)
            length = r.randrange(6, 22)
            for k in range(length):
                e = math.sin(math.pi * (k + 0.5) / length)
                img[y, (x0 + k) % S] += np.array([26.0, 30.0, 26.0]) * e
                img[(y + 1) % S, (x0 + k) % S] -= 14.0 * e
        for _ in range(5):   # a peeling strip's dark edge
            y = r.randrange(S)
            for x in range(S):
                img[(y + int(round(math.sin(x * 0.3)))) % S, x] -= 12.0
    img += ((rng.random((S, S)) - 0.5) * 11.0)[..., None]
    save(img, "bark_%s" % name)


def leaf_shape(kind, size):
    """A leaf's outline as points round (0, 0), tip toward +x."""
    pts = []
    n = 40
    for i in range(n):
        a = i / float(n) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        if kind == "lance":       # an ash leaflet: narrow, pointed both ends
            x, y = ca * size, sa * size * 0.3
        elif kind == "lobed":     # maple: five lobes
            k = 0.62 + 0.38 * abs(math.cos(a * 2.5)) ** 0.7
            x, y = ca * size * k, sa * size * k
        elif kind == "toothed":   # hornbeam: a pointed oval with a saw edge
            k = 1.0 + 0.1 * math.cos(a * 14.0)
            x, y = ca * size * k, sa * size * 0.52 * k * (1.0 - 0.3 * max(0.0, ca))
        elif kind == "round":     # crab apple: small and nearly round, a short point
            x, y = ca * size * 0.9 + (size * 0.14 if ca > 0.93 else 0.0), sa * size * 0.72
        else:                     # wild cherry: long, drooping, drawn-out tip
            x, y = ca * size * 1.05 + (size * 0.2 if ca > 0.94 else 0.0), sa * size * 0.42 * (1.0 - 0.3 * max(0.0, ca))
        pts.append((x, y))
    return pts


def draw_leaf(d, cx, cy, ang, size, col, kind):
    ca, sa = math.cos(ang), math.sin(ang)
    d.polygon([(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in leaf_shape(kind, size)], fill=col)
    rib = tuple(min(255, int(c * 1.13)) for c in col[:3]) + (255,)
    d.line([(cx - ca * size * 0.7, cy - sa * size * 0.7), (cx + ca * size * 0.8, cy + sa * size * 0.8)], fill=rib, width=1)


def green(p, r, depth):
    k = (0.62 + 0.5 * depth) * r.uniform(0.92, 1.08)
    b = p["green"]
    return (int(b[0] * k), int(b[1] * k), int(b[2] * k), 255)


def leaves(name, p):
    """A solid canopy tile: layered leaves over deep shade, tiling."""
    r = random.Random(p["seed"] + 2)
    big = Image.new("RGBA", (S * 3 * 4, S * 3 * 4), p["shade"] + (255,))
    d = ImageDraw.Draw(big)
    spots = [(r.uniform(0, S), r.uniform(0, S), r.uniform(0, math.tau), r.random()) for _ in range(p["count"])]
    spots.sort(key=lambda s: s[3])
    for x, y, ang, depth in spots:
        size = p["leaf_px"] * r.uniform(0.85, 1.15)
        col = green(p, r, depth)
        for i in range(3):
            for j in range(3):
                draw_leaf(d, (x + i * S) * 4, (y + j * S) * 4, ang, size * 4, col, p["leaf"])
    out = big.crop((S * 4, S * 4, S * 8, S * 8)).resize((S, S), Image.BOX).convert("RGB")
    arr = np.asarray(out).astype(np.float32)
    arr *= (0.9 + 0.2 * np.random.default_rng(p["seed"]).random((S, S)))[..., None]
    save(arr, "leaves_%s" % name)


def card(name, p):
    """A cut-out spray seen flat: twigs from the middle, leaves along them
    (ash's leaflets in pairs along each stalk, the others singly)."""
    r = random.Random(p["seed"] + 3)
    k = 4
    big = Image.new("RGBA", (S * k, S * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    c = S * k / 2.0
    arms = 5 if p["leaf"] == "lance" else 6
    a0 = r.uniform(0, math.tau)
    at = []
    for i in range(arms):
        a = a0 + i * math.tau / arms + r.uniform(-0.25, 0.25)
        length = S * k * r.uniform(0.36, 0.46)
        x, y = c, c
        steps = 12
        for s in range(steps):
            a += r.uniform(-0.16, 0.16)
            nx = x + math.cos(a) * length / steps
            ny = y + math.sin(a) * length / steps
            d.line([(x, y), (nx, ny)], fill=p["twig"] + (255,), width=3)
            x, y = nx, ny
            if s >= 1:
                spread = 1.0 if p["leaf"] == "lance" else (0.9 if p["leaf"] == "long" else 1.2)
                for side in (-1, 1):
                    la = a + side * spread + r.uniform(-0.2, 0.2)
                    off = p["leaf_px"] * k
                    at.append((x + math.cos(la) * off, y + math.sin(la) * off, la, r.random()))
        at.append((x + math.cos(a) * 3 * k, y + math.sin(a) * 3 * k, a, 1.0))
    at.sort(key=lambda s: s[3])
    for x, y, ang, depth in at:
        draw_leaf(d, x, y, ang, p["leaf_px"] * 1.1 * k * r.uniform(0.85, 1.15), green(p, r, depth), p["leaf"])
    arr = np.asarray(big).astype(np.float32).reshape(S, k, S, k, 4)
    cover = arr[..., 3:4] / 255.0
    alpha = cover.mean(axis=(1, 3))[..., 0]
    rgb = (arr[..., :3] * cover).sum(axis=(1, 3)) / np.maximum(cover.sum(axis=(1, 3)), 1e-3)
    rgb *= (0.92 + 0.16 * np.random.default_rng(p["seed"]).random((S, S)))[..., None]
    out = np.dstack([np.clip(rgb, 0, 255), np.where(alpha > 0.45, 255, 0)])
    Image.fromarray(out.astype(np.uint8), "RGBA").save(os.path.join(OUT, "card_%s.png" % name))


def endgrain(name, p):
    """A cut end: bark ring, wood with rings, a darker heart where the species has one."""
    rng = np.random.default_rng(p["seed"] + 4)
    img = np.zeros((S, S, 3), np.float32)
    barkc = np.array(p["bark"], np.float32)
    wood = np.array(p["wood"], np.float32)
    c = (S - 1) / 2.0
    wob = tile_noise(rng, 5, 3.0)
    for y in range(S):
        for x in range(S):
            dist = math.hypot(x - c, y - c) + (wob[y, x] - 0.5) * 2.0
            if dist > 28.5:
                img[y, x] = barkc * (0.85 + 0.3 * wob[y, x])
            else:
                ring = 0.5 + 0.5 * math.sin(dist * 1.9)
                img[y, x] = wood - p["ring"] * ring ** (3.0 if name == "ash" else 1.0) - (p["heart"] if dist < 13 else 0.0)
    img += ((rng.random((S, S)) - 0.5) * 6.0)[..., None]
    save(img, "endgrain_%s" % name)


if __name__ == "__main__":
    for name, p in SPECIES.items():
        bark(name, p)
        leaves(name, p)
        card(name, p)
        endgrain(name, p)
    print("wrote", 4 * len(SPECIES), "textures to", os.path.normpath(OUT))
