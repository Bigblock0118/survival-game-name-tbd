#!/usr/bin/env python3
"""Paints the leaf cards of the card-tree trial (Block, 2026-12-28).

Pixel art at the blocks' 64 pixels a metre, drawn straight at that size, in
one muted woodland palette: shadows cooler, tips warmer (the block textures'
rule), no pure black or white.

    python3 tools/trees/card_proto/paint_cards.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).parent

# Darkest (cool) to lightest (warm).
OAK = [(33, 47, 39), (45, 60, 41), (60, 74, 43), (76, 88, 45), (98, 102, 52)]
OAK_TWIG = (66, 54, 42)
SPRUCE = [(25, 38, 37), (32, 49, 41), (42, 61, 45), (55, 73, 49), (76, 87, 56)]
SPRUCE_TWIG = (72, 54, 42)


def oak_leaf(d, x, y, angle, size, tone):
    """A leaf `size` pixels long from its stalk: lobed, edged in the shade
    below, with a midrib, so each leaf reads on its own."""
    ca, sa = math.cos(angle), math.sin(angle)

    def at(u, v):
        return (x + ca * u - sa * v, y + sa * u + ca * v)
    w = size * 0.3
    shape = [at(0, 0), at(size * 0.25, -w * 0.9), at(size * 0.45, -w * 0.6), at(size * 0.7, -w),
             at(size, 0), at(size * 0.7, w), at(size * 0.45, w * 0.6), at(size * 0.25, w * 0.9)]
    d.polygon(shape, fill=OAK[tone] + (255,), outline=OAK[max(0, tone - 1)] + (255,))
    d.line([at(1, 0), at(size * 0.7, 0)], fill=OAK[min(4, tone + 1)] + (255,))


def oak_cluster(seed, s=80):
    """Rosettes of leaves at the ends of twigs, spread unevenly, with sky
    between them."""
    rng = random.Random(seed)
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    mid = s / 2
    spots = []
    while len(spots) < 13:
        a, r = rng.uniform(0, math.tau), math.sqrt(rng.random()) * s * 0.34
        p = (mid + math.cos(a) * r, mid + math.sin(a) * r)
        if all(math.dist(p, q) > 13 for q in spots) or rng.random() < 0.02:
            spots.append(p)
    for p in spots:
        d.line([(mid, mid + 4), p], fill=OAK_TWIG + (255,))
    spots.sort(key=lambda p: -p[1])   # low rosettes behind, high ones in front
    for k, (cx, cy) in enumerate(spots):
        high = 1 if cy < mid - 4 else (-1 if cy > mid + 10 else 0)
        turn = rng.uniform(0, math.tau)
        for i in range(6):
            a = turn + i * math.tau / 6 + rng.uniform(-0.3, 0.3)
            tone = max(0, min(4, 2 + high + rng.choice((-1, 0, 0, 1))))
            oak_leaf(d, cx + math.cos(a) * 1.5, cy + math.sin(a) * 1.5, a, rng.uniform(7.5, 10.5), tone)
    return img


def spruce_bough(seed, w=128, h=96):
    """A bough seen from above: the stem along the middle, side twigs raked
    forward and hung with needles, the whole narrowing to the tip."""
    rng = random.Random(seed)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    mid = h / 2

    def needles(a, b, length, tone):
        ax, ay = a
        bx, by = b
        along = math.atan2(by - ay, bx - ax)
        n = int(math.hypot(bx - ax, by - ay) / 1.6) + 2
        for i in range(n):
            f = i / n
            px, py = ax + (bx - ax) * f, ay + (by - ay) * f
            for side in (-1, 1):
                na = along + side * rng.uniform(0.55, 1.05)
                ln = length * rng.uniform(0.7, 1.15) * (1.0 - 0.3 * f)
                t = max(0, min(4, tone + rng.randint(-1, 1) + (1 if f > 0.78 else 0)))
                d.line([(px, py), (px + math.cos(na) * ln, py + math.sin(na) * ln)], fill=SPRUCE[t] + (255,))

    for layer, tone in ((0, 1), (1, 2)):
        x = 3.0 + layer * 5.0
        while x < w * 0.88:
            f = x / w
            reach = h * 0.47 * (1.0 - f) ** 0.65 * min(1.0, 0.5 + f * 3.0) * rng.uniform(0.75, 1.1)
            for side in (-1, 1):
                ang = side * rng.uniform(0.8, 1.05)
                bx = x + rng.uniform(-2, 2)
                end = (bx + math.cos(ang) * reach, mid + math.sin(ang) * reach)
                d.line([(bx, mid), end], fill=SPRUCE_TWIG + (255,))
                needles((bx, mid), end, 6.0, tone)
            x += rng.uniform(13, 17)
    d.line([(0, mid), (w * 0.9, mid)], fill=SPRUCE_TWIG + (255,), width=2)
    needles((w * 0.06, mid), (w * 0.95, mid), 6.5, 3)
    return img


def pad(img):
    """Carry the colour of the nearest leaf into the clear pixels, so smaller
    mip levels keep no dark edge."""
    px = img.load()
    w, h = img.size
    todo = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] == 0]
    for _ in range(12):
        new = {}
        for x, y in todo:
            near = [px[i, j] for i, j in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                    if 0 <= i < w and 0 <= j < h and (px[i, j][3] or px[i, j][:3] != (0, 0, 0))]
            if near:
                new[(x, y)] = tuple(sum(c[k] for c in near) // len(near) for k in range(3)) + (0,)
        for k, v in new.items():
            px[k] = v
        todo = [p for p in todo if p not in new]
    return img


def main():
    pad(oak_cluster(4)).save(OUT / "oak_cluster.png")
    pad(spruce_bough(9)).save(OUT / "spruce_bough.png")


if __name__ == "__main__":
    main()
