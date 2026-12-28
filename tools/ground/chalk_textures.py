#!/usr/bin/env python3
"""Chalk and flint-band pictures (Block, 2026-12-27; docs/roadmap/chalk-and-flint.md).

Draws, in the style of the other rock textures (soft band noise, 64 x 64,
tiling), the block faces chalk_top, chalk_side, flint_band_top,
flint_band_side and the rubble's block picture chalk_rubble, and makes the
item icons by recolouring the game's own icons: chalk_rubble from
limestone_rubble, chalk_powder from ochre_powder, white_paint from red_paint
and white_water_paint from red_water_paint.

Run from the repository root: python3 tools/ground/chalk_textures.py [outdir]
Without an outdir it writes into assets/textures/. Needs numpy and Pillow.
"""
import os
import sys

import numpy as np
from PIL import Image

N = 64
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def noise(seed, cells, octaves=3):
    """Tiling value noise, 0..1, N x N."""
    rng = np.random.default_rng(seed)
    out = np.zeros((N, N))
    amp = 1.0
    tot = 0.0
    for o in range(octaves):
        c = cells * (2 ** o)
        g = rng.random((c, c))
        # bilinear upsample of a wrapped grid
        xs = np.arange(N) * c / N
        x0 = np.floor(xs).astype(int)
        f = xs - x0
        f = f * f * (3 - 2 * f)
        x1 = (x0 + 1) % c
        a = g[np.ix_(x0, x0)] * (1 - f)[None, :] * (1 - f)[:, None]
        b = g[np.ix_(x0, x1)] * f[None, :] * (1 - f)[:, None]
        cc = g[np.ix_(x1, x0)] * (1 - f)[None, :] * f[:, None]
        d = g[np.ix_(x1, x1)] * f[None, :] * f[:, None]
        out += (a + b + cc + d) * amp
        tot += amp
        amp *= 0.5
    return out / tot


def to_img(rgb):
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")


CHALK = np.array([232.0, 230.0, 220.0])
GREY = np.array([196.0, 194.0, 186.0])


def chalk_base(seed, bedding):
    n1 = noise(seed, 4)
    n2 = noise(seed + 1, 8)
    mix = (0.6 * n1 + 0.4 * n2)[..., None]
    img = CHALK + (GREY - CHALK) * np.clip((mix - 0.45) * 2.2, 0, 1)
    if bedding:
        # faint horizontal bedding lines
        rows = (noise(seed + 2, 6, 2)[:, :1] - 0.5)
        line = np.sin(np.arange(N) * 2 * np.pi / 16.0 + 6.0 * rows[:, 0])[:, None, None]
        img = img - 6.0 * np.clip(line, 0, 1) - 4.0 * (noise(seed + 3, 16, 1)[..., None] > 0.82)
    # fine grey flecks
    rng = np.random.default_rng(seed + 9)
    fl = rng.random((N, N)) > 0.985
    img[fl] = img[fl] - 22.0
    return img


def _wrap(d):
    """Shortest signed distance on the tile's wrapped axis."""
    return (d + N / 2.0) % N - N / 2.0


def flint_shapes(seed, nodules):
    """Masks of knobbly flint pieces: each (cx, cy, rx, ry, angle) is an ellipse whose
    edge is pushed in and out by noise, so the pieces are lumpy, not neat ovals."""
    yy, xx = np.mgrid[0:N, 0:N].astype(float)
    wob = (noise(seed + 11, 10, 3) - 0.5) * 1.1
    dist = np.full((N, N), 9.0)
    for cx, cy, rx, ry, ang in nodules:
        dx = _wrap(xx - cx)
        dy = yy - cy
        c, sn = np.cos(ang), np.sin(ang)
        u = (dx * c + dy * sn) / rx
        v = (-dx * sn + dy * c) / ry
        # a flatter-topped, lumpier shape than an ellipse (exponent 2.4)
        d = (np.abs(u) ** 2.4 + np.abs(v) ** 2.4) ** (1.0 / 1.2) + wob
        dist = np.minimum(dist, d)
    return dist


def seam_nodules(seed, yc):
    """One irregular seam of flint across the tile: pieces of all sizes that touch and
    overlap, thick in places and pinched out in others, with a few loose pieces above
    and below it, the way a flint seam lies along a bedding plane in a chalk cliff."""
    rng = np.random.default_rng(seed)
    out = []
    x = float(rng.integers(0, N))
    end = x + N
    phase = rng.random() * 6.28
    while x < end:
        length = float(rng.integers(6, 22))
        thick = max(3.6, length * float(rng.uniform(0.34, 0.62)))
        # the seam wanders up and down along the face, and pinches in and out
        wander = 2.6 * np.sin((x / N) * 6.28 * 2 + phase) + 1.2 * np.sin((x / N) * 6.28 * 5 + phase * 2)
        cy = yc + wander + float(rng.uniform(-1.6, 1.6))
        ang = float(rng.uniform(-0.28, 0.28))
        out.append((x + length / 2.0, cy, length / 2.0, thick / 2.0, ang))
        if rng.random() < 0.22:
            # a knob stuck to the side of the piece
            out.append((x + length * float(rng.uniform(0.2, 0.8)), cy + float(rng.choice([-1, 1])) * thick * 0.55,
                        float(rng.uniform(2.0, 4.0)), float(rng.uniform(1.6, 3.0)), 0.0))
        x += length * float(rng.uniform(0.5, 0.85))
        if rng.random() < 0.18:
            x += float(rng.integers(3, 8))   # a gap where the seam is broken
    for _ in range(int(rng.integers(3, 6))):
        # loose pieces above and below the seam, small
        side = float(rng.choice([-1, 1]))
        out.append((float(rng.uniform(0, N)), yc + side * float(rng.uniform(10, 24)),
                    float(rng.uniform(1.5, 4.5)), float(rng.uniform(1.2, 3.0)), float(rng.uniform(-0.5, 0.5))))
    return out


def scatter_nodules(seed, count):
    """Broken flint lying about on a top face: a few lumps of different sizes."""
    rng = np.random.default_rng(seed)
    out = []
    for i in range(count):
        big = rng.random() < 0.3
        rx = float(rng.uniform(4.0, 7.5)) if big else float(rng.uniform(1.6, 4.0))
        ry = rx * float(rng.uniform(0.45, 0.85))
        out.append((float(rng.uniform(0, N)), float(rng.uniform(5, N - 5)), rx, ry, float(rng.uniform(0, 3.14))))
    return out


def with_flint(img, seed, nodules):
    dist = flint_shapes(seed, nodules)
    mask = dist < 1.0
    # a pale cortex of chalk-white round each piece, fading into a faint grey stain
    rind = (dist >= 1.0) & (dist < 1.32)
    halo = (dist >= 1.32) & (dist < 1.9)
    tone = noise(seed + 4, 6, 3)
    patina = noise(seed + 5, 9, 2)
    yy = np.mgrid[0:N, 0:N][0].astype(float)
    out = img.copy()
    out = np.where(halo[..., None], out * 0.93 - 3.0, out)
    out = np.where(rind[..., None], out * 0.35 + np.array([244.0, 240.0, 226.0]) * 0.65, out)
    # the glassy core: blue-black to brown-black, paler toward its edge, lit from above
    core = np.array([24.0, 25.0, 32.0]) + 70.0 * np.clip((tone[..., None] - 0.35) * 2.0, 0, 1) ** 1.5
    warm = np.array([54.0, 44.0, 36.0])
    core = core * (1.0 - 0.45 * np.clip((patina[..., None] - 0.5) * 3.0, 0, 1)) + warm * 0.45 * np.clip((patina[..., None] - 0.5) * 3.0, 0, 1)
    edge = np.clip((dist - 0.62) / 0.38, 0, 1)[..., None]
    core = core + edge * np.array([46.0, 44.0, 40.0])
    out = np.where(mask[..., None], core, out)
    # a few small glassy glints on the broken faces
    rng = np.random.default_rng(seed + 21)
    glint = mask & (rng.random((N, N)) > 0.975)
    out = np.where(glint[..., None], np.array([120.0, 120.0, 130.0]), out)
    return out


def voronoi_rubble(seed):
    rng = np.random.default_rng(seed)
    pts = rng.random((40, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N]
    best = np.full((N, N), 1e9)
    second = np.full((N, N), 1e9)
    idx = np.zeros((N, N), int)
    for i, (px, py) in enumerate(pts):
        dx = np.minimum(np.abs(xx - px), N - np.abs(xx - px))
        dy = np.minimum(np.abs(yy - py), N - np.abs(yy - py))
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < best
        second = np.where(closer, best, np.minimum(second, d))
        idx = np.where(closer, i, idx)
        best = np.minimum(best, d)
    shade = rng.random(40)
    base = (224.0 + shade[idx] * 18.0 - 8.0)[..., None] * np.array([1.0, 0.99, 0.95])
    base = base - 10.0 * (noise(seed + 1, 8, 2)[..., None] - 0.5) * 2
    grout = ((second - best) < 1.4)[..., None]
    img = np.where(grout, np.array([176.0, 172.0, 162.0]), base)
    return img


def recolour_white(src, strong_only=True):
    """Red contents of an icon to chalk white, keeping its shading."""
    a = np.array(src.convert("RGBA")).astype(float)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    sat = (mx - mn) / np.maximum(mx, 1.0)
    red = (r > g * 1.35) & (sat > 0.45)
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    white = np.clip(150.0 + lum * 0.62, 0, 250)
    for k, m in enumerate([1.0, 1.0, 0.95]):
        a[..., k] = np.where(red, white * m, a[..., k])
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def chalk_rubble_icon(src):
    a = np.array(src.convert("RGBA")).astype(float)
    rgb = a[..., :3]
    rgb = rgb * 0.55 + np.array([250.0, 249.0, 242.0]) * 0.45
    rgb = rgb - np.array([0.0, 0.0, 6.0])
    a[..., :3] = rgb
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets", "textures")
    bdir = os.path.join(out, "blocks")
    idir = os.path.join(out, "items")
    os.makedirs(bdir, exist_ok=True)
    os.makedirs(idir, exist_ok=True)
    to_img(chalk_base(101, False)).save(os.path.join(bdir, "chalk_top.png"))
    to_img(chalk_base(102, True)).save(os.path.join(bdir, "chalk_side.png"))
    # Variants (the game picks one per block by position), so a run of flint-band blocks
    # doesn't repeat one stamp: each has its own seam at a slightly different height.
    for suffix, k in [("", 0), ("_b", 1), ("_c", 2), ("_d", 3)]:
        yc = [33.0, 28.0, 37.0, 31.0][k]
        side = chalk_base(104 + 10 * k, True)
        # a flint seam across the face, not rows of dots (Block, 2026-12-28: "like a domino")
        to_img(with_flint(side, 8 + 10 * k, seam_nodules(8 + 10 * k, yc))).save(os.path.join(bdir, "flint_band_side%s.png" % suffix))
    for suffix, k in [("", 0), ("_b", 1)]:
        to_img(with_flint(chalk_base(103 + 10 * k, False), 7 + 10 * k, scatter_nodules(7 + 10 * k, 9))).save(os.path.join(bdir, "flint_band_top%s.png" % suffix))
    to_img(voronoi_rubble(55)).save(os.path.join(bdir, "chalk_rubble.png"))
    iroot = os.path.join(ROOT, "assets", "textures", "items")
    chalk_rubble_icon(Image.open(os.path.join(iroot, "limestone_rubble.png"))).save(os.path.join(idir, "chalk_rubble.png"))
    recolour_white(Image.open(os.path.join(iroot, "ochre_powder.png"))).save(os.path.join(idir, "chalk_powder.png"))
    recolour_white(Image.open(os.path.join(iroot, "red_paint.png"))).save(os.path.join(idir, "white_paint.png"))
    recolour_white(Image.open(os.path.join(iroot, "red_water_paint.png"))).save(os.path.join(idir, "white_water_paint.png"))


if __name__ == "__main__":
    main()
