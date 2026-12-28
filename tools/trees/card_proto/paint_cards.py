#!/usr/bin/env python3
"""Paints the leaf cluster cards of the card-tree trial (Block, 2026-12-28).

An oak cluster (lobed leaves on twigs, with gaps) and a spruce bough seen from
above (side twigs and needles, with gaps). Muted woodland colours, shadows
cooler than the lights. Drawn large and scaled down; the colour is carried
out past the leaf edges so smaller mip levels keep no dark fringe.

    python3 tools/trees/card_proto/paint_cards.py
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).parent

OAK = [(52, 70, 42), (72, 93, 48), (90, 110, 52), (108, 127, 59), (127, 141, 66)]
OAK_TWIG = (84, 68, 48)
SPRUCE = [(30, 49, 44), (41, 64, 52), (55, 80, 60), (71, 97, 68), (92, 114, 76)]
SPRUCE_TWIG = (92, 68, 50)


def shift(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


def oak_leaf(d, x, y, angle, length, colour):
    """One lobed leaf from its stalk at (x, y), pointing along `angle`."""
    ca, sa = math.cos(angle), math.sin(angle)
    left, right = [], []
    steps = 26
    for i in range(steps + 1):
        t = i / steps
        # Narrow at the stalk, widest past the middle, rounded lobes down each side.
        body = math.sin(math.pi * min(t * 0.92 + 0.04, 1.0)) ** 0.8 * (0.55 + 0.45 * t)
        lobe = 0.72 + 0.28 * abs(math.sin(t * math.pi * 3.6 + 0.5))
        w = length * 0.36 * body * lobe
        px, py = x + ca * length * t, y + sa * length * t
        left.append((px - sa * w, py + ca * w))
        right.append((px + sa * w, py - ca * w))
    shape = left + right[::-1]
    d.polygon(shape, fill=colour + (255,))
    d.line(shape + [shape[0]], fill=shift(colour, 0.78) + (255,), width=3)
    # One half a shade lighter, and the midrib.
    mid = [(x + ca * length * i / 8, y + sa * length * i / 8) for i in range(9)]
    d.polygon(left + [(x + ca * length, y + sa * length), (x, y)], fill=shift(colour, 1.09) + (255,))
    d.line(mid[:8], fill=shift(colour, 1.28) + (255,), width=4)


def oak_cluster(seed):
    rng = random.Random(seed)
    s = 512
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base = (s * 0.48, s * 0.66)
    tips = []
    for k in range(7):
        a = -math.pi / 2 + (k - 3) * 0.72 + rng.uniform(-0.3, 0.3)
        r = rng.uniform(0.16, 0.36) * s
        end = (base[0] + math.cos(a) * r, base[1] + math.sin(a) * r * 0.95)
        d.line([base, end], fill=OAK_TWIG + (255,), width=8)
        tips.append((a, end))
    # Back to front, the back leaves darker.
    leaves = []
    for layer in range(3):
        for a, end in tips:
            for _ in range((3, 2, 2)[layer]):
                f = rng.uniform(0.25, 1.0)
                at = (base[0] + (end[0] - base[0]) * f + rng.uniform(-20, 20),
                    base[1] + (end[1] - base[1]) * f + rng.uniform(-20, 20))
                la = a + rng.uniform(-1.5, 1.5)
                tone = OAK[min(4, max(0, layer + rng.randint(0, 2)))]
                leaves.append((at, la, rng.uniform(0.12, 0.18) * s, tone))
    for at, la, length, tone in leaves:
        oak_leaf(d, at[0], at[1], la, length, tone)
    return img


def spruce_bough(seed):
    rng = random.Random(seed)
    w, h = 1024, 512
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    mid = h * 0.5

    def needles(a, b, spread, tone_base):
        ax, ay = a
        bx, by = b
        along = math.atan2(by - ay, bx - ax)
        n = int(math.hypot(bx - ax, by - ay) / 6) + 2
        for i in range(n):
            f = i / n
            px, py = ax + (bx - ax) * f, ay + (by - ay) * f
            for side in (-1, 1):
                na = along + side * rng.uniform(0.6, 1.0)
                ln = spread * rng.uniform(0.75, 1.15) * (1.0 - 0.35 * f)
                tone = SPRUCE[min(4, max(0, tone_base + rng.randint(-1, 1) + (1 if f > 0.75 else 0)))]
                d.line([(px, py), (px + math.cos(na) * ln, py + math.sin(na) * ln)], fill=tone + (255,), width=8)

    # Side twigs behind, then in front; the bough narrows to its tip.
    for layer, tone in ((0, 1), (1, 2)):
        x = 30.0 + layer * 34.0
        side = 1 if layer == 0 else -1
        while x < w * 0.9:
            f = x / w
            reach = h * 0.46 * (1.0 - f) ** 0.7 * min(1.0, 0.45 + f * 3.0) * rng.uniform(0.8, 1.1)
            for sd in (side, -side):
                ang = sd * rng.uniform(0.85, 1.05)
                bx = x + rng.uniform(-12, 12)
                end = (bx + math.cos(ang) * reach, mid + math.sin(ang) * reach)
                d.line([(bx, mid), end], fill=SPRUCE_TWIG + (255,), width=6)
                needles((bx, mid), end, 34.0, tone)
            x += rng.uniform(76, 96)
    d.line([(0, mid), (w * 0.93, mid)], fill=SPRUCE_TWIG + (255,), width=16)
    needles((w * 0.1, mid), (w * 0.95, mid), 40.0, 3)
    return img


def pad(img):
    """Spread the leaf colour into the clear pixels round it."""
    rgb = img.convert("RGB")
    a = img.getchannel("A")
    solid = a.point(lambda v: 255 if v >= 96 else 0)
    for _ in range(24):
        grown = rgb.filter(ImageFilter.MaxFilter(3))
        rgb = Image.composite(rgb, grown, solid)
        solid = solid.filter(ImageFilter.MaxFilter(3))
    rgb.putalpha(a)
    return rgb


def shrink(img, size):
    # Pillow weighs RGBA by its alpha when it scales, so no dark edge comes in.
    return pad(img.resize(size, Image.BOX))


def main():
    shrink(oak_cluster(4), (128, 128)).save(OUT / "oak_cluster.png")
    shrink(spruce_bough(9), (256, 128)).save(OUT / "spruce_bough.png")


if __name__ == "__main__":
    main()
