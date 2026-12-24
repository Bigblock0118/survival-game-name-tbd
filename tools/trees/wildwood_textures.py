"""Bark, leaf, leaf-card and end-grain textures for the wildwood's trees
(beech and small-leaved lime, the linden), 64x64 like the other tree textures.

    python3 tools/trees/wildwood_textures.py

Writes assets/textures/entities/{bark,leaves,card,endgrain}_{beech,linden}.png.
Fixed seeds, so a run gives the same files.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 64
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "entities")


def tile_noise(rng, cells, blur):
    """Soft tiling noise in 0..1: random cells, wrapped, blurred."""
    a = rng.random((cells, cells))
    im = Image.fromarray((a * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC)
    big = Image.new("L", (S * 3, S * 3))
    for i in range(3):
        for j in range(3):
            big.paste(im, (i * S, j * S))
    big = big.filter(ImageFilter.GaussianBlur(blur))
    return np.asarray(big.crop((S, S, S * 2, S * 2))).astype(np.float32) / 255.0


def save(arr, name):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def bark_beech():
    """Smooth silver-grey bark: faint horizontal wrinkles, pale lichen blotches."""
    rng = np.random.default_rng(11)
    base = np.array([82.0, 84.0, 78.0])
    n = tile_noise(rng, 6, 2.5)
    fine = rng.random((S, S)).astype(np.float32)
    img = np.zeros((S, S, 3), np.float32) + base
    img *= (0.9 + 0.2 * n)[..., None]
    img += ((fine - 0.5) * 9.0)[..., None]
    # Short horizontal wrinkles (lenticel lines), a little darker.
    r = random.Random(12)
    for _ in range(26):
        y = r.randrange(S)
        x0 = r.randrange(S)
        length = r.randrange(4, 14)
        dark = r.uniform(10, 22)
        for k in range(length):
            img[y, (x0 + k) % S] -= dark * math.sin(math.pi * (k + 0.5) / length)
    # Lichen: a few soft greenish and pale patches.
    patch = tile_noise(rng, 4, 4.0)
    green = np.clip((patch - 0.58) * 5.0, 0, 1)[..., None]
    img = img * (1 - green * 0.35) + np.array([92.0, 104.0, 80.0]) * green * 0.35
    pale = np.clip((tile_noise(rng, 5, 3.0) - 0.62) * 5.0, 0, 1)[..., None]
    img = img * (1 - pale * 0.3) + np.array([108.0, 110.0, 102.0]) * pale * 0.3
    save(img, "bark_beech")


def bark_linden():
    """Dark grey-brown bark of an old lime: close vertical ridges with deep,
    dark fissures between them (darker and more ridged at Kyle's ask, 2026-12-23)."""
    rng = np.random.default_rng(21)
    base = np.array([86.0, 75.0, 61.0])
    img = np.zeros((S, S, 3), np.float32) + base
    img *= (0.86 + 0.28 * tile_noise(rng, 7, 2.0))[..., None]
    r = random.Random(22)
    # Fissures wander down the texture and wrap top to bottom.
    for _ in range(24):
        x = r.uniform(0, S)
        y0 = r.randrange(S)
        length = r.randrange(26, 60)
        dark = r.uniform(30, 48)
        for k in range(length):
            x += r.uniform(-0.4, 0.4)
            xi = int(round(x)) % S
            yi = (y0 + k) % S
            edge = math.sin(math.pi * (k + 0.5) / length)
            img[yi, xi] -= dark * edge
            img[yi, (xi - 1) % S] -= dark * 0.35 * edge
            img[yi, (xi + 1) % S] += 13.0 * edge     # the ridge's lit shoulder
    img += ((rng.random((S, S)) - 0.5) * 12.0)[..., None]
    save(img, "bark_linden")


def leaf_shape(kind, size):
    """A leaf's outline as points round (0, 0), tip toward +x."""
    pts = []
    for i in range(20):
        a = i / 20.0 * math.tau
        if kind == "beech":
            # An oval, pointed at the tip, widest in the middle.
            x = math.cos(a) * size
            y = math.sin(a) * size * 0.56 * (1.0 - 0.25 * max(0.0, math.cos(a)))
        else:
            # A heart: broad and lobed at the stalk, a drawn-out tip.
            x = math.cos(a) * size * 0.95
            y = math.sin(a) * size * 0.86 * (1.0 - 0.55 * max(0.0, math.cos(a)) ** 1.5)
            if abs(math.sin(a)) < 0.3 and math.cos(a) < 0:
                x += size * 0.3
            if math.cos(a) > 0.92:
                x += size * 0.22
        pts.append((x, y))
    return pts


def draw_leaf(d, cx, cy, ang, size, col, kind):
    ca, sa = math.cos(ang), math.sin(ang)
    pts = [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in leaf_shape(kind, size)]
    d.polygon(pts, fill=col)
    # The midrib, a shade lighter.
    rib = tuple(min(255, int(c * 1.13)) for c in col[:3]) + (255,)
    d.line([(cx - ca * size * 0.7, cy - sa * size * 0.7), (cx + ca * size * 0.8, cy + sa * size * 0.8)], fill=rib, width=1)


def greens(kind, r, depth):
    """A leaf green: beech deep and cool, lime lighter and yellower."""
    if kind == "beech":
        base = (56, 90, 44)
    else:
        base = (82, 108, 48)
    k = (0.62 + 0.5 * depth) * r.uniform(0.92, 1.08)
    return (int(base[0] * k), int(base[1] * k), int(base[2] * k), 255)


def leaves(kind, seed):
    """A solid canopy tile: layered leaves over deep shade, tiling."""
    r = random.Random(seed)
    big = Image.new("RGBA", (S * 3 * 4, S * 3 * 4), (22, 36, 20, 255) if kind == "beech" else (28, 40, 20, 255))
    d = ImageDraw.Draw(big)
    count = 420 if kind == "beech" else 340
    spots = [(r.uniform(0, S), r.uniform(0, S), r.uniform(0, math.tau), r.random()) for _ in range(count)]
    spots.sort(key=lambda s: s[3])
    for x, y, ang, depth in spots:
        size = (3.0 if kind == "beech" else 3.3) * r.uniform(0.85, 1.15)
        col = greens(kind, r, depth)
        for i in range(3):
            for j in range(3):
                draw_leaf(d, (x + i * S) * 4, (y + j * S) * 4, ang, size * 4, col, kind)
    out = big.crop((S * 4, S * 4, S * 8, S * 8)).resize((S, S), Image.BOX).convert("RGB")
    arr = np.asarray(out).astype(np.float32)
    arr *= (0.9 + 0.2 * np.random.default_rng(seed).random((S, S)))[..., None]   # leaf-to-leaf grain
    save(arr, "leaves_%s" % kind)


def card(kind, seed):
    """A cut-out spray seen flat: twigs from the middle, leaves along them."""
    r = random.Random(seed)
    k = 4
    big = Image.new("RGBA", (S * k, S * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    c = S * k / 2.0
    twig = (70, 62, 50, 255) if kind == "beech" else (78, 64, 46, 255)
    arms = 6
    a0 = r.uniform(0, math.tau)
    leaves_at = []
    for i in range(arms):
        a = a0 + i * math.tau / arms + r.uniform(-0.25, 0.25)
        length = S * k * r.uniform(0.36, 0.46)
        x, y = c, c
        steps = 12
        for s in range(steps):
            a += r.uniform(-0.16, 0.16)
            nx = x + math.cos(a) * length / steps
            ny = y + math.sin(a) * length / steps
            d.line([(x, y), (nx, ny)], fill=twig, width=3)
            x, y = nx, ny
            if s >= 1:
                # Beech leaves sit in two flat rows; lime's hang on long stalks.
                for side in (-1, 1):
                    la = a + side * (1.05 if kind == "beech" else 1.25) + r.uniform(-0.25, 0.25)
                    off = (3.0 if kind == "beech" else 3.4) * k
                    leaves_at.append((x + math.cos(la) * off, y + math.sin(la) * off, la, r.random()))
        leaves_at.append((x + math.cos(a) * 3 * k, y + math.sin(a) * 3 * k, a, 1.0))
    leaves_at.sort(key=lambda s: s[3])
    for x, y, ang, depth in leaves_at:
        size = (3.3 if kind == "beech" else 3.7) * k * r.uniform(0.85, 1.15)
        draw_leaf(d, x, y, ang, size, greens(kind, r, depth), kind)
    # A hard cut-out edge like the other cards: average the colour of the
    # covered pixels only, so the edge keeps its leaf colour.
    arr = np.asarray(big).astype(np.float32).reshape(S, k, S, k, 4)
    cover = arr[..., 3:4] / 255.0
    alpha = cover.mean(axis=(1, 3))[..., 0]
    rgb = (arr[..., :3] * cover).sum(axis=(1, 3)) / np.maximum(cover.sum(axis=(1, 3)), 1e-3)
    rgb *= (0.92 + 0.16 * np.random.default_rng(seed).random((S, S)))[..., None]
    out = np.dstack([np.clip(rgb, 0, 255), np.where(alpha > 0.45, 255, 0)])
    Image.fromarray(out.astype(np.uint8), "RGBA").save(os.path.join(OUT, "card_%s.png" % kind))


def endgrain(kind, seed):
    """A cut end: bark ring, pale wood with rings. Beech is pinkish-buff with
    no dark heart; lime is pale cream, almost without figure."""
    rng = np.random.default_rng(seed)
    img = np.zeros((S, S, 3), np.float32)
    bark = np.array([118.0, 120.0, 114.0]) if kind == "beech" else np.array([96.0, 86.0, 72.0])
    wood = np.array([214.0, 182.0, 146.0]) if kind == "beech" else np.array([226.0, 210.0, 170.0])
    ring_dark = 16.0 if kind == "beech" else 9.0
    c = (S - 1) / 2.0
    wob = tile_noise(rng, 5, 3.0)
    for y in range(S):
        for x in range(S):
            dx, dy = x - c, y - c
            dist = math.hypot(dx, dy) + (wob[y, x] - 0.5) * 2.0
            if dist > 28.5:
                img[y, x] = bark * (0.85 + 0.3 * wob[y, x])
            else:
                ring = 0.5 + 0.5 * math.sin(dist * 1.9)
                img[y, x] = wood - ring_dark * ring - (4.0 if dist < 9 and kind == "beech" else 0.0)
    if kind == "beech":
        # Fine rays out from the middle, the fleck beech wood is known by.
        r = random.Random(seed)
        for _ in range(40):
            a = r.uniform(0, math.tau)
            d0 = r.uniform(4, 22)
            for k in range(r.randrange(3, 7)):
                x = int(round(c + math.cos(a) * (d0 + k)))
                y = int(round(c + math.sin(a) * (d0 + k)))
                img[y, x] -= 12.0
    img += ((rng.random((S, S)) - 0.5) * 6.0)[..., None]
    save(img, "endgrain_%s" % kind)


if __name__ == "__main__":
    bark_beech()
    bark_linden()
    for kind, seed in (("beech", 31), ("linden", 41)):
        leaves(kind, seed)
        card(kind, seed + 1)
        endgrain(kind, seed + 2)
    print("wrote 8 textures to", os.path.normpath(OUT))
