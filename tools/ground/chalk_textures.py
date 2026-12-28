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


def flint_lumps(seed, rows):
    """Masks of black nodules in ragged rows (a lump's edge wobbles with noise)."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:N, 0:N]
    wob = (noise(seed + 11, 16, 2) - 0.5) * 0.9
    mask = np.zeros((N, N))
    rind = np.zeros((N, N))
    for cy in rows:
        x = int(rng.integers(0, 5))
        while x < N - 4:
            w = int(rng.integers(6, 13))
            h = int(rng.integers(3, 6))
            cx = x + w / 2.0
            cyy = cy + int(rng.integers(-1, 2))
            dx = (xx - cx) / (w / 2.0)
            dy = (yy - cyy) / float(h)
            d = dx * dx + dy * dy + wob
            mask = np.maximum(mask, (d < 1.0).astype(float))
            rind = np.maximum(rind, ((d < 1.9) & (d >= 1.0)).astype(float))
            x += w + int(rng.integers(2, 7))
    return mask, rind


def with_flint(img, seed, rows):
    mask, rind = flint_lumps(seed, rows)
    tone = noise(seed + 4, 8, 2)[..., None]
    flint = np.array([52.0, 52.0, 60.0]) + 26.0 * tone
    out = img.copy()
    # a pale rind and a soft grey shadow round each nodule
    out = np.where(rind[..., None] > 0, out * 0.55 + np.array([232.0, 228.0, 214.0]) * 0.45 - 14.0, out)
    out = np.where(mask[..., None] > 0, flint, out)
    top = (mask > 0) & (np.roll(mask, 1, axis=0) == 0)
    out = np.where(top[..., None], np.array([92.0, 90.0, 98.0]), out)
    bot = (mask > 0) & (np.roll(mask, -1, axis=0) == 0)
    out = np.where(bot[..., None], np.array([26.0, 24.0, 28.0]), out)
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
    to_img(with_flint(chalk_base(103, False), 7, [16, 46])).save(os.path.join(bdir, "flint_band_top.png"))
    side = chalk_base(104, True)
    # a flint band fills the block: rows of nodules in the chalk
    to_img(with_flint(side, 8, [14, 32, 50])).save(os.path.join(bdir, "flint_band_side.png"))
    to_img(voronoi_rubble(55)).save(os.path.join(bdir, "chalk_rubble.png"))
    iroot = os.path.join(ROOT, "assets", "textures", "items")
    chalk_rubble_icon(Image.open(os.path.join(iroot, "limestone_rubble.png"))).save(os.path.join(idir, "chalk_rubble.png"))
    recolour_white(Image.open(os.path.join(iroot, "ochre_powder.png"))).save(os.path.join(idir, "chalk_powder.png"))
    recolour_white(Image.open(os.path.join(iroot, "red_paint.png"))).save(os.path.join(idir, "white_paint.png"))
    recolour_white(Image.open(os.path.join(iroot, "red_water_paint.png"))).save(os.path.join(idir, "white_water_paint.png"))


if __name__ == "__main__":
    main()
