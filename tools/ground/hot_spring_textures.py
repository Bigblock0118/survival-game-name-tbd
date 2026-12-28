"""Ground at the hot springs in the volcanic fields (Block, 2026-12-27;
HotSprings): `sinter_crust`, pale silica laid down by the spring's water in
shallow terraces with fine ridges and a faint warm stain where the water runs
over it, and `sulphur_crust`, ochre-yellow crust round the steam vents,
patchy over scorched grey-brown ground with a few pale crystals. Each has two
variants that only move the detail about, 64 px per 1 m face in the style of
docs/texture_style.md (flat neutral light, seamless, restrained detail, no
neon). Sides stay plain dirt.

usage: python3 -I tools/ground/hot_spring_textures.py BLOCK_DIR [OUT_DIR]
BLOCK_DIR holds the game's dirt_1.png and dirt_2.png (assets/textures/blocks)."""
import os
import sys

import numpy as np
from PIL import Image

BLK = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else BLK
S = 4
N = 64 * S


def rng(s):
    return np.random.default_rng(s)


def band(seed, lo, hi, n=N):
    """Wrapping noise with waves between lo and hi per tile."""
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


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def load(name):
    """A game texture, tiled up to N px (wrap-aware bicubic)."""
    im = Image.open(os.path.join(BLK, name + ".png")).convert("RGB")
    big = Image.new("RGB", (192, 192))
    for j in range(3):
        for i in range(3):
            big.paste(im, (i * 64, j * 64))
    big = big.resize((192 * S, 192 * S), Image.BICUBIC)
    return np.asarray(big.crop((64 * S, 64 * S, 128 * S, 128 * S))).astype(np.float32) / 255


def cells(seed, count):
    """Wrapping Voronoi: distance to the nearest cell centre and the gap to
    the second nearest (small along the cell walls), for the crust's polygons."""
    r = rng(seed)
    pts = r.random((count, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N] + 0.5
    d1 = np.full((N, N), 1e9, np.float32)
    d2 = np.full((N, N), 1e9, np.float32)
    for py, px in pts:
        dy = (yy - py + N / 2) % N - N / 2
        dx = (xx - px + N / 2) % N - N / 2
        d = np.sqrt(dx * dx + dy * dy).astype(np.float32)
        nd2 = np.where(d < d1, d1, np.minimum(d2, d))
        d1 = np.minimum(d1, d)
        d2 = nd2
    return d1, d2 - d1


def down(img):
    h = img.reshape(64, S, 64, S, -1).mean((1, 3))
    blur = (np.roll(h, 1, 0) + np.roll(h, -1, 0) + np.roll(h, 1, 1) + np.roll(h, -1, 1)) / 4
    return np.clip(h + (h - blur) * 0.2, 0, 1)


def save(img, name):
    a = (np.clip(down(img), 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGB").save(os.path.join(OUT, name + ".png"))
    print(name, np.round(a.reshape(-1, 3).mean(0)))


def full(c):
    return np.broadcast_to(c, (N, N, 3)).copy()


def sinter(v):
    seed = 9300 + v * 41
    dirt = load("dirt_%d" % (1 if v == 1 else 2))
    grey = dirt.mean(-1, keepdims=True)
    base = (dirt * 0.55 + grey * 0.45) * 0.9
    # Pale silica terraces: wavy contour bands of slightly different tone.
    flow = band(seed, 1, 3) * 0.7 + band(seed + 1, 3, 8) * 0.3
    terr = np.sin((flow * 3.2 + band(seed + 2, 6, 14) * 0.15) * np.pi * 2.0) * 0.5 + 0.5
    cream = full(col(214, 208, 190))
    shade = full(col(190, 184, 166))
    crust = mix(cream, shade, 0.2 + terr * 0.6)
    # Sharp thin ridges where one terrace lips over the next.
    ridge = np.exp(-np.abs(np.sin(flow * 3.2 * np.pi)) * 6.0)
    crust = mix(crust, full(col(238, 234, 220)), ridge * 0.55)
    # A faint warm stain (iron and algae) in the low bands.
    stain = np.clip(band(seed + 3, 2, 6) * 0.4 + 0.6, 0, 1) * (1.0 - terr) ** 1.5 * 0.7
    crust = mix(crust, full(col(204, 160, 104)), stain)
    # Broad patches where the crust is thin and the ground shows through.
    thick = band(seed + 4, 1, 3.5) * 0.85 + band(seed + 5, 4, 9) * 0.3
    cover = np.clip(1.5 + thick * 0.22, 0, 1) ** 1.1
    img = mix(base, crust, cover)
    speck = rng(seed + 6).random((N, N)) < 0.003
    img[speck] = img[speck] * 0.5 + col(240, 238, 228) * 0.5
    return img


def sulphur(v):
    seed = 9400 + v * 43
    dirt = load("dirt_%d" % (1 if v == 1 else 2))
    grey = dirt.mean(-1, keepdims=True)
    # Scorched ground: darker, greyer, a little warm.
    base = (dirt * 0.45 + grey * 0.55) * 0.62 + col(20, 16, 8) * 0.4
    # Ochre-yellow crust in lumpy patches, a deeper orange-ochre in the thick.
    thick = band(seed, 1, 3) * 0.8 + band(seed + 1, 3, 8) * 0.45
    cover = np.clip(1.25 + thick * 0.35, 0, 1) ** 1.2
    yel = full(col(190, 166, 74))
    deep = full(col(164, 132, 58))
    pale = full(col(212, 196, 124))
    mott = band(seed + 2, 3, 12)
    crust = mix(mix(yel, deep, 0.25 + mott * 0.15), pale, np.clip(band(seed + 3, 5, 16) * 0.3 - 0.1, 0, 1))
    img = mix(base, crust, cover)
    # Fine cracks where the crust broke and scorched ground shows.
    _, gap = cells(seed + 4, 26)
    crack = np.clip(1.0 - gap / (0.45 * S), 0, 1)
    img = mix(img, base * 0.8, crack * cover * 0.35)
    # A few pale needle crystals: tiny bright specks.
    speck = rng(seed + 5).random((N, N)) < 0.004
    img[speck] = img[speck] * 0.35 + col(246, 232, 150) * 0.65
    return img


for v in (1, 2):
    save(sinter(v), "sinter_crust_%d" % v)
    save(sulphur(v), "sulphur_crust_%d" % v)
