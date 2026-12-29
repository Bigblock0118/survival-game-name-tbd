#!/usr/bin/env python3
"""Paints the card trees' leaf pictures (Block, 2026-12-28: "build all trees
in the card style"; docs/design/card-trees.md).

Pixel art at about the blocks' 64 pixels a metre, drawn straight at that size,
in one muted woodland palette: shadows cooler, tips warmer (the block
textures' rule), no pure black or white. Each species keeps its own leaf
outline and its own warmth.

    python3 tools/trees/paint_card_leaves.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "assets/models/trees/card"

# Each species' middle leaf colour (sRGB); the ramp round it is made below.
MID = {
    "alder": (45, 59, 41), "ash": (70, 84, 49), "beech": (63, 75, 41),
    "birch": (92, 103, 55), "crab_apple": (69, 79, 47), "elm": (71, 81, 44),
    "hornbeam": (56, 72, 40), "larch": (90, 99, 57), "linden": (76, 86, 46),
    "maple": (68, 83, 41), "oak": (60, 74, 43), "pine": (53, 69, 57),
    "spruce": (42, 60, 45), "wild_cherry": (60, 73, 40), "yew": (34, 48, 35),
}
# How much lighter or darker, and how warm (+) or cool (-), each of the five
# tones is: darkest and coolest first.
RAMP = [(0.56, -6), (0.75, -3), (1.0, 0), (1.24, 4), (1.52, 8)]
TWIG = (66, 54, 42)


def tones(species):
    r, g, b = MID[species]
    return [(max(12, min(232, int(r * k + warm))), max(14, min(232, int(g * k))),
             max(12, min(232, int(b * k - warm)))) for k, warm in RAMP]


def pick(rng, base):
    return max(0, min(4, base + rng.choice((-1, 0, 0, 1))))


class Pen:
    """Draws in one species' tones round a leaf's own axis."""

    def __init__(self, d, cols):
        self.d = d
        self.cols = cols

    def shape(self, x, y, angle, size, points, tone, rib=True):
        """`points` are (along, across) as shares of `size`, one side; the
        other side mirrors them."""
        ca, sa = math.cos(angle), math.sin(angle)

        def at(u, v):
            return (x + ca * u * size - sa * v * size, y + sa * u * size + ca * v * size)
        side = [at(u, -v) for u, v in points]
        side += [at(u, v) for u, v in reversed(points)]
        self.d.polygon(side, fill=self.cols[tone] + (255,), outline=self.cols[max(0, tone - 1)] + (255,))
        if rib:
            self.d.line([at(0.1, 0), at(0.7, 0)], fill=self.cols[min(4, tone + 1)] + (255,))


# (along, across) outlines of one leaf, from the stalk (0) to the tip (1).
LOBED = [(0, 0), (0.25, 0.27), (0.45, 0.18), (0.7, 0.3), (1, 0)]
OVAL = [(0, 0), (0.25, 0.26), (0.55, 0.32), (0.82, 0.2), (1.02, 0)]
POINTED = [(0, 0), (0.22, 0.22), (0.48, 0.27), (0.75, 0.15), (1.1, 0)]
NARROW = [(0, 0), (0.2, 0.14), (0.5, 0.18), (0.8, 0.1), (1.15, 0)]
ROUND = [(0, 0), (0.15, 0.3), (0.45, 0.44), (0.78, 0.36), (0.9, 0.06), (0.86, 0)]
TOOTHED = [(0, 0), (0.2, 0.3), (0.32, 0.25), (0.48, 0.34), (0.6, 0.27), (0.76, 0.24), (1.05, 0)]
DIAMOND = [(0, 0), (0.35, 0.36), (0.62, 0.2), (1.08, 0)]
HEART = [(0.08, 0), (-0.02, 0.22), (0.18, 0.44), (0.52, 0.36), (1.05, 0)]
PALMATE = [(0.05, 0), (0.0, 0.5), (0.3, 0.26), (0.55, 0.56), (0.62, 0.18), (1.05, 0)]


def rosettes(rng, img, species, outline, leaf, per, count, ash=False):
    """Bunches of leaves at twig ends, spread unevenly, sky between them."""
    d = ImageDraw.Draw(img)
    pen = Pen(d, tones(species))
    s = img.width
    mid = s / 2
    spots = []
    tries = 0
    while len(spots) < count and tries < 4000:
        tries += 1
        a, r = rng.uniform(0, math.tau), math.sqrt(rng.random()) * s * 0.34
        p = (mid + math.cos(a) * r, mid + math.sin(a) * r)
        if all(math.dist(p, q) > leaf[1] * 1.25 for q in spots) or rng.random() < 0.02:
            spots.append(p)
    for p in spots:
        d.line([(mid, mid + 4), p], fill=TWIG + (255,))
    spots.sort(key=lambda p: -p[1])   # low bunches behind, high ones in front
    for cx, cy in spots:
        high = 1 if cy < mid - 5 else (-1 if cy > mid + 12 else 0)
        turn = rng.uniform(0, math.tau)
        if ash:
            # A compound leaf: a stalk with leaflets in pairs and one at the tip.
            for i in range(3):
                a = turn + i * math.tau / 3 + rng.uniform(-0.3, 0.3)
                ln = leaf[1] * 1.7
                end = (cx + math.cos(a) * ln, cy + math.sin(a) * ln)
                d.line([(cx, cy), end], fill=TWIG + (255,))
                for k in (0.25, 0.55, 0.85):
                    bx, by = cx + (end[0] - cx) * k, cy + (end[1] - cy) * k
                    for side in (-1, 1):
                        pen.shape(bx, by, a + side * 0.95, rng.uniform(*leaf), outline, pick(rng, 2 + high), rib=False)
                pen.shape(end[0], end[1], a, rng.uniform(*leaf), outline, pick(rng, 2 + high), rib=False)
            continue
        for i in range(per):
            a = turn + i * math.tau / per + rng.uniform(-0.3, 0.3)
            pen.shape(cx + math.cos(a) * 1.5, cy + math.sin(a) * 1.5, a, rng.uniform(*leaf), outline, pick(rng, 2 + high))
    return img


def tufts(rng, img, species, count, needles, length, spread):
    """Bunches of needles fanning from twig ends (pine: long, larch: soft)."""
    d = ImageDraw.Draw(img)
    cols = tones(species)
    s = img.width
    mid = s / 2
    spots = []
    tries = 0
    while len(spots) < count and tries < 4000:
        tries += 1
        a, r = rng.uniform(0, math.tau), math.sqrt(rng.random()) * s * 0.34
        p = (mid + math.cos(a) * r, mid + math.sin(a) * r * 0.85)
        if all(math.dist(p, q) > length * 0.55 for q in spots):
            spots.append(p)
    for p in spots:
        d.line([(mid, mid + 4), p], fill=TWIG + (255,))
    spots.sort(key=lambda p: -p[1])
    for cx, cy in spots:
        high = 1 if cy < mid - 5 else (-1 if cy > mid + 12 else 0)
        out = math.atan2(cy - mid - 6, cx - mid)
        for _ in range(needles):
            a = out + rng.uniform(-spread, spread)
            ln = length * rng.uniform(0.65, 1.1)
            d.line([(cx, cy), (cx + math.cos(a) * ln, cy + math.sin(a) * ln)], fill=cols[pick(rng, 2 + high)] + (255,))
    return img


def needled_twig(d, rng, cols, a, b, length, tone):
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
            d.line([(px, py), (px + math.cos(na) * ln, py + math.sin(na) * ln)], fill=cols[t] + (255,))


def yew_spray(rng, img):
    """Flat sprays of short dark needles along twigs, very dense."""
    d = ImageDraw.Draw(img)
    cols = tones("yew")
    s = img.width
    mid = s / 2
    for k in range(46):
        a = rng.uniform(0, math.tau)
        r = math.sqrt(rng.random()) * s * 0.3
        at = (mid + math.cos(a) * r, mid + math.sin(a) * r * 0.9)
        out = a + rng.uniform(-1.0, 1.0)
        end = (at[0] + math.cos(out) * s * 0.13, at[1] + math.sin(out) * s * 0.13 + 3)
        d.line([at, end], fill=TWIG + (255,))
        needled_twig(d, rng, cols, at, end, 5.5, 1 + (k * 3) // 46)
    return img


def spruce_bough(rng, img):
    """A bough seen from above: the stem along the middle, side twigs raked
    forward and hung with needles, the whole narrowing to the tip."""
    d = ImageDraw.Draw(img)
    cols = tones("spruce")
    w, h = img.size
    mid = h / 2
    stalk = (72, 54, 42)
    for layer, tone in ((0, 1), (1, 2)):
        x = 3.0 + layer * 5.0
        while x < w * 0.88:
            f = x / w
            reach = h * 0.47 * (1.0 - f) ** 0.65 * min(1.0, 0.5 + f * 3.0) * rng.uniform(0.75, 1.1)
            for side in (-1, 1):
                ang = side * rng.uniform(0.8, 1.05)
                bx = x + rng.uniform(-2, 2)
                end = (bx + math.cos(ang) * reach, mid + math.sin(ang) * reach)
                d.line([(bx, mid), end], fill=stalk + (255,))
                needled_twig(d, rng, cols, (bx, mid), end, 6.0, tone)
            x += rng.uniform(13, 17)
    d.line([(0, mid), (w * 0.9, mid)], fill=stalk + (255,), width=2)
    needled_twig(d, rng, cols, (w * 0.06, mid), (w * 0.95, mid), 6.5, 3)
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


# species: (outline, leaf length in pixels, leaves a bunch, bunches)
BROAD = {
    "alder": (ROUND, (9.0, 11.5), 5, 17), "beech": (POINTED, (9.0, 12.0), 6, 16),
    "birch": (DIAMOND, (6.5, 8.5), 6, 20), "crab_apple": (OVAL, (8.0, 10.5), 6, 17),
    "elm": (TOOTHED, (9.0, 12.0), 5, 17), "hornbeam": (TOOTHED, (8.0, 10.5), 6, 18),
    "linden": (HEART, (10.0, 13.0), 5, 15), "maple": (PALMATE, (11.0, 14.0), 5, 13),
    "oak": (LOBED, (9.0, 12.5), 6, 14), "wild_cherry": (NARROW, (10.0, 13.0), 5, 16),
}
SIZE = 96


def leaf_picture(species):
    rng = random.Random(species)
    if species == "spruce":
        return pad(spruce_bough(rng, Image.new("RGBA", (128, 96), (0, 0, 0, 0))))
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    if species == "pine":
        return pad(tufts(rng, img, species, 26, 24, 16.0, 1.7))
    if species == "larch":
        return pad(tufts(rng, img, species, 30, 20, 9.0, math.pi))
    if species == "yew":
        return pad(yew_spray(rng, img))
    if species == "ash":
        return pad(rosettes(rng, img, species, NARROW, (6.5, 8.5), 0, 11, ash=True))
    outline, leaf, per, count = BROAD[species]
    return pad(rosettes(rng, img, species, outline, leaf, per, count))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for species in sorted(MID):
        leaf_picture(species).save(OUT / f"{species}_leaves.png")
    print(f"{len(MID)} leaf pictures in {OUT}")


if __name__ == "__main__":
    main()
