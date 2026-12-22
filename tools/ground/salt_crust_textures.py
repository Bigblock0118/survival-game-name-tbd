"""Salt-crusted ground round a salt spring (Block chose salt, 2026-12-22;
SaltSprings): the game's own dirt, damp and darker, under a thin white crust
of salt that dries in a net of polygons with hairline cracks, thicker in
patches and thin where the mud shows through. Two variants that only move
the detail about, 64 px per 1 m face in the style of docs/texture_style.md
(flat neutral light, seamless, restrained detail). Sides stay plain dirt.

usage: python3 -I tools/ground/salt_crust_textures.py BLOCK_DIR [OUT_DIR]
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


def crust(v):
    seed = 9100 + v * 37
    dirt = load("dirt_%d" % (1 if v == 1 else 2))
    # Damp salty mud: the dirt darker and a touch greyer.
    grey = dirt.mean(-1, keepdims=True)
    mud = (dirt * 0.7 + grey * 0.3) * 0.78
    # How thick the crust lies: broad patches, thin where the mud shows.
    thick = band(seed, 1, 3.5) * 0.85 + band(seed + 1, 4, 9) * 0.3
    cover = np.clip(1.0 + thick * 0.22, 0, 1) ** 1.5
    # The crust itself: off-white with a faint warm-grey mottle.
    white = col(214, 209, 196)
    shade = col(186, 180, 166)
    mott = band(seed + 2, 4, 14)
    salt = mix(np.broadcast_to(white, (N, N, 3)).copy(), np.broadcast_to(shade, (N, N, 3)), 0.3 + mott * 0.12)
    # Polygons with raised rims and hairline cracks along their walls.
    _, gap = cells(seed + 3, 12)
    rim = np.exp(-gap / (1.6 * S))
    crack = np.clip(1.0 - gap / (0.7 * S), 0, 1)
    salt = mix(salt, np.broadcast_to(col(238, 236, 228), (N, N, 3)), rim * 0.25)
    img = mix(mix(mud, salt, 0.3), salt, cover)
    # Cracks open the crust to the mud below, and dry seams of crust run over the mud.
    img = mix(img, mud, crack * np.clip(cover * 1.3, 0, 1) * 0.6)
    img = mix(img, salt, rim * (1.0 - cover) * 0.4)
    # A few grains of crystal catching no light (flat look): tiny pale specks.
    speck = rng(seed + 4).random((N, N)) < 0.0035
    img[speck] = img[speck] * 0.4 + col(248, 247, 242) * 0.6
    return img


for v in (1, 2):
    save(crust(v), "salt_crust_%d" % v)
