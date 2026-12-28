"""Subsoil and mud ground (Block, 2026-12-27, questions 98801 to 98803): the
paler, stonier earth under the topsoil, and the dark wet mud of still-water
beds, muddy shores and estuary flats. Both are the game's own dirt textures
recoloured through a new colour ramp, with their own detail laid over: pale
pebbles and clay streaks in the subsoil, a smooth wet sheen, small puddled
dimples and fine silt layers in the mud. 64 px per 1 m face in the style of
docs/texture_style.md (flat neutral light, seamless, restrained detail).

Writes the block faces subsoil_1, subsoil_2, loose_subsoil, mud_top_1,
mud_top_2, mud_side, loose_mud, and the item icons subsoil and mud (the
game's dirt pile icon, recoloured the same way).

usage: python3 -I tools/ground/mud_subsoil_textures.py TEXTURE_DIR [OUT_DIR]
TEXTURE_DIR is assets/textures (holding blocks/dirt_1.png, items/dirt.png...);
OUT_DIR (default TEXTURE_DIR) gets blocks/ and items/ the same way."""
import os
import sys

import numpy as np
from PIL import Image

SRC = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else SRC
N = 64


def rng(s):
    return np.random.default_rng(s)


def band(seed, lo, hi, n=N):
    """Wrapping noise with waves between lo and hi per tile, unit variance."""
    w = rng(seed).standard_normal((n, n))
    f = np.fft.fft2(w)
    ky = np.fft.fftfreq(n)[:, None] * n
    kx = np.fft.fftfreq(n)[None, :] * n
    k = np.sqrt(kx ** 2 + ky ** 2)
    f[(k < lo) | (k > hi)] = 0
    o = np.real(np.fft.ifft2(f))
    o -= o.mean()
    return o / o.std()


def col(*c):
    return np.array(c, np.float32) / 255


def load(path):
    return np.asarray(Image.open(os.path.join(SRC, path)).convert("RGBA")).astype(np.float32) / 255


def lum(rgb):
    return rgb[..., 0] * 0.3 + rgb[..., 1] * 0.59 + rgb[..., 2] * 0.11


def ramp(L, stops):
    """Colour for luminance L (0-1 array) along `stops`, [(L, colour)...]."""
    out = np.zeros(L.shape + (3,), np.float32)
    xs = [s[0] for s in stops]
    for ch in range(3):
        out[..., ch] = np.interp(L, xs, [s[1][ch] for s in stops])
    return out


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def save(rel, rgb, alpha=None):
    a = np.ones(rgb.shape[:2], np.float32) if alpha is None else alpha
    arr = np.dstack([np.clip(rgb, 0, 1), a])
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray((arr * 255 + 0.5).astype(np.uint8), "RGBA").save(path)


def norm_lum(L, lo=0.0, hi=1.0):
    """Stretch luminance of a source texture to span lo..hi."""
    a, b = np.percentile(L, 2), np.percentile(L, 98)
    return lo + (hi - lo) * np.clip((L - a) / max(b - a, 1e-4), 0, 1)


# Subsoil sits next to the dirt above it, so it is only a little paler and
# yellower, with about the same grain (Block, 2026-12-28, test build 6: the
# first draft was far busier and more orange than the dirt and looked out of place).
SUB_RAMP = [(0.0, col(98, 74, 50)), (0.5, col(118, 90, 61)), (1.0, col(136, 107, 75))]
MUD_RAMP = [(0.0, col(38, 31, 24)), (0.5, col(72, 60, 46)), (1.0, col(108, 94, 74))]


def pebbles(seed, count, light, dark, size=(1, 3)):
    """A mask of small wrapping blobs: (mask, shade) where shade is +1 light, -1 dark."""
    r = rng(seed)
    mask = np.zeros((N, N), np.float32)
    shade = np.zeros((N, N), np.float32)
    for _ in range(count):
        cx, cy = r.integers(0, N, 2)
        rx = r.uniform(size[0], size[1]) + 0.5
        ry = r.uniform(size[0], size[1]) + 0.5
        s = light if r.random() < 0.6 else dark
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                if (dx / rx) ** 2 + (dy / ry) ** 2 <= 1.0:
                    mask[(cy + dy) % N, (cx + dx) % N] = 1
                    shade[(cy + dy) % N, (cx + dx) % N] = s
    return mask, shade


def subsoil_face(src, seed):
    d = load(src)
    L = norm_lum(lum(d[..., :3]), 0.12, 0.88)
    L = np.clip(L + 0.08 * band(seed, 1, 4), 0, 1)
    rgb = ramp(L, SUB_RAMP)
    # Clay streaks: long soft pale and rusty bands.
    streak = band(seed + 1, 2, 5)
    rgb = mix(rgb, col(132, 104, 72), np.clip(streak - 1.0, 0, 1) * 0.35)
    rgb = mix(rgb, col(108, 80, 52), np.clip(-streak - 1.0, 0, 1) * 0.3)
    # Small stones: pale chips and grey flints.
    m, s = pebbles(seed + 2, 9, 1.0, -1.0, size=(1, 1))
    rgb = mix(rgb, col(148, 128, 100), m * (s > 0) * 0.55)
    rgb = mix(rgb, col(88, 76, 62), m * (s < 0) * 0.5)
    return rgb


def mud_top(src, seed):
    d = load(src)
    L = norm_lum(lum(d[..., :3]), 0.2, 0.7)
    # Smooth it: the wet surface has little grain, with soft blotches.
    L = 0.55 * L + 0.45 * (0.5 + 0.18 * band(seed, 1, 3))
    rgb = ramp(np.clip(L, 0, 1), MUD_RAMP)
    # Wet sheen: patches a little lighter and bluer.
    sheen = band(seed + 3, 2, 5)
    rgb = mix(rgb, col(92, 90, 84), np.clip(sheen - 0.9, 0, 1) * 0.35)
    # Dimples, drawn dark with a lighter lip below.
    m, s = pebbles(seed + 4, 9, 1.0, -1.0, size=(1, 1))
    rgb = mix(rgb, col(44, 36, 28), m * 0.6)
    lip = np.roll(m, 1, axis=0) * (1 - m)
    rgb = mix(rgb, col(104, 94, 78), lip * 0.4)
    return rgb


def mud_side(seed):
    base = 0.5 + 0.10 * band(seed, 1, 3)
    # Fine silt layers: horizontal wavy bands.
    yy = np.arange(N)[:, None] / N
    wob = 0.012 * band(seed + 1, 1, 3)
    layers = np.sin((yy + wob) * 2 * np.pi * 9)
    L = np.clip(base + 0.09 * layers + 0.04 * band(seed + 2, 6, 14), 0, 1)
    rgb = ramp(L, MUD_RAMP)
    m, s = pebbles(seed + 5, 6, 1.0, -1.0, size=(1, 1))
    rgb = mix(rgb, col(112, 100, 84), m * (s > 0) * 0.6)
    return rgb


def recolour_loose(src, stops, seed, wet=False):
    d = load(src)
    L = norm_lum(lum(d[..., :3]), 0.05, 0.95)
    rgb = ramp(L, stops)
    if wet:
        rgb = mix(rgb, col(96, 90, 80), np.clip(band(seed, 2, 5) - 1.0, 0, 1) * 0.5)
    return rgb


def icon(stops, wet):
    d = load("items/dirt.png")
    a = d[..., 3]
    L = norm_lum(lum(d[..., :3])[a > 0.5], 0.05, 0.95)
    full = np.zeros((N, N), np.float32)
    full[a > 0.5] = L
    rgb = ramp(full, stops)
    if wet:
        # a glossy, smooth pile: pull the grain toward the middle
        rgb = ramp(0.5 + 0.5 * (full - 0.5), stops)
    out = d.copy()
    out[..., :3] = np.where((a > 0.5)[..., None], rgb, d[..., :3])
    return out


def main():
    save("blocks/subsoil_1.png", subsoil_face("blocks/dirt_1.png", 11))
    save("blocks/subsoil_2.png", subsoil_face("blocks/dirt_2.png", 23))
    save("blocks/loose_subsoil.png", recolour_loose("blocks/loose_dirt.png", SUB_RAMP, 31))
    save("blocks/mud_top_1.png", mud_top("blocks/dirt_1.png", 41))
    save("blocks/mud_top_2.png", mud_top("blocks/dirt_2.png", 53))
    save("blocks/mud_side.png", mud_side(61))
    save("blocks/loose_mud.png", recolour_loose("blocks/loose_dirt.png", MUD_RAMP, 71, wet=True))
    for name, stops, wet in (("subsoil", SUB_RAMP, False), ("mud", MUD_RAMP, True)):
        ic = icon(stops, wet)
        os.makedirs(os.path.join(OUT, "items"), exist_ok=True)
        Image.fromarray((np.clip(ic, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, "items", name + ".png"))


main()
