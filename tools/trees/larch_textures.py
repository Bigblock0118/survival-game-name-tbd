#!/usr/bin/env python3
"""Larch's tree textures (the taiga; Block's biome list, number 4).

Siberian larch (Larix sibirica), drawn procedurally at 4x and scaled down
to the 64 px entity textures:
- card: a drooping branchlet hung with soft rosettes of short needles (the
  short shoots carry 20 to 40 needles each), a light, slightly yellow green;
- leaves: the same tufts packed into a crown texture, with dark gaps;
- bark: reddish brown, scaly plates parted by grey-brown fissures (made from
  the pine's plates, greyer and redder);
- end grain: a red-brown heartwood with a narrow pale sapwood ring.

Run from the repository root: python3 tools/trees/larch_textures.py
then `godot --headless --path . --import`.
"""
import math
import random

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

SRC = "assets/textures/entities/"
S = 4            # drawn at S times the final size
N = 64 * S
NEEDLE = [(118, 150, 58), (136, 166, 66), (104, 138, 52), (150, 176, 78)]


def rosette(d, cx, cy, r, rng, alpha=255):
    """One short shoot: 20 to 30 needles fanning out from a point."""
    count = rng.randint(20, 30)
    for k in range(count):
        a = rng.uniform(0, math.tau)
        ln = r * rng.uniform(0.6, 1.0)
        # Needles droop a little and are drawn foreshortened up and down.
        ex = cx + math.cos(a) * ln
        ey = cy + math.sin(a) * ln * 0.75 + ln * 0.15
        col = NEEDLE[rng.randrange(len(NEEDLE))]
        d.line([(cx, cy), (ex, ey)], fill=col + (alpha,), width=S)
    d.ellipse([cx - S * 0.6, cy - S * 0.6, cx + S * 0.6, cy + S * 0.6], fill=(84, 96, 44, alpha))


def card(rng):
    im = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # A twig across the card, sagging in the middle, with side branchlets.
    pts = []
    for i in range(9):
        f = i / 8.0
        pts.append((N * (0.06 + 0.88 * f), N * (0.3 + 0.28 * math.sin(f * math.pi) + rng.uniform(-0.02, 0.02))))
    d.line(pts, fill=(92, 64, 46, 255), width=2 * S)
    spots = list(pts[1:-1])
    for i in range(1, len(pts) - 1):
        x, y = pts[i]
        for side in (-1, 1):
            # Branchlets hang down from the twig, and a few rise above it.
            ln = rng.uniform(0.16, 0.3) * N if side > 0 else rng.uniform(0.06, 0.14) * N
            bx, by = x + rng.uniform(-0.07, 0.07) * N, y + side * ln
            d.line([(x, y), (bx, by)], fill=(92, 64, 46, 255), width=S)
            spots.append((bx, by))
            spots.append(((x + bx) / 2, (y + by) / 2))
    rng.shuffle(spots)
    for x, y in spots:
        rosette(d, x, y, N * rng.uniform(0.08, 0.11), rng)
    im = im.resize((64, 64), Image.LANCZOS)
    a = im.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    im.putalpha(a)
    return im


def leaves(rng):
    im = Image.new("RGBA", (N, N), (38, 52, 28, 255))
    d = ImageDraw.Draw(im)
    for _ in range(170):
        x, y = rng.uniform(0, N), rng.uniform(0, N)
        for ox in (-N, 0, N):       # tiled: tufts wrap round the edges
            for oy in (-N, 0, N):
                if -N * 0.15 < x + ox < N * 1.15 and -N * 0.15 < y + oy < N * 1.15:
                    rosette(d, x + ox, y + oy, N * rng.uniform(0.05, 0.075), random.Random(int(x * 7 + y)))
    return im.convert("RGB").resize((64, 64), Image.LANCZOS)


def tint(im, rgb, keep=0.35):
    """Keep `keep` of each pixel's own colour, the rest its brightness times rgb."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            lum = (p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11) / 255.0
            px[x, y] = tuple(int(min(255, p[i] * keep + lum * rgb[i] * 255 * (1 - keep))) for i in range(3))
    return im


def bark():
    im = Image.open(SRC + "bark_pine.png").convert("RGB")
    im = ImageEnhance.Contrast(im).enhance(1.2)
    im = tint(im, (0.95, 0.66, 0.55), keep=0.3)
    return ImageEnhance.Brightness(im).enhance(0.82)


def endgrain():
    im = Image.open(SRC + "endgrain_pine.png").convert("RGB")
    px = im.load()
    for y in range(64):
        for x in range(64):
            r = math.hypot(x - 31.5, y - 31.5)
            p = px[x, y]
            if r < 19:     # the red-brown heart, much wider than the pine's
                f = (0.95, 0.66, 0.52)
            elif r < 25:   # a narrow pale sapwood
                f = (1.0, 0.92, 0.78)
            else:          # bark
                f = (0.9, 0.7, 0.6)
            px[x, y] = tuple(int(min(255, p[i] * f[i])) for i in range(3))
    return im.filter(ImageFilter.SMOOTH)


def main():
    rng = random.Random(4304)
    card(rng).save(SRC + "card_larch.png")
    leaves(rng).save(SRC + "leaves_larch.png")
    bark().save(SRC + "bark_larch.png")
    endgrain().save(SRC + "endgrain_larch.png")


if __name__ == "__main__":
    main()
