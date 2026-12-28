"""Ground at the hot springs in the volcanic fields (Block, 2026-12-27;
HotSprings): `sinter_crust`, pale silica laid down by the spring's water in
shallow terraces with fine ridges and a faint warm stain where the water runs
over it, and `sulphur_crust`, ochre-yellow crust round the steam vents,
in crisp plates with thin dark cracks and a few pale crystals. Each has two
variants that only move the detail about, 64 px per 1 m face in the style of
docs/texture_style.md (flat neutral light, seamless, restrained detail, no
neon). Each has side variants too (`*_side_1`/`_2`): sinter's is the dirt wall with a
ragged lip of the crust along the top and its stain running down; sulphur's is
layered sulphur-stained mineral all the way down, no dirt (Block, 2026-12-28: "block sides lacked texture").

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


def plates(seed, count):
    """Wrapping Voronoi plates: the index of the nearest centre, the distance
    to it and the gap to the second nearest (small along the walls)."""
    r = rng(seed)
    pts = r.random((count, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N] + 0.5
    d1 = np.full((N, N), 1e9, np.float32)
    d2 = np.full((N, N), 1e9, np.float32)
    idx = np.zeros((N, N), np.int32)
    for k, (py, px) in enumerate(pts):
        dy = (yy - py + N / 2) % N - N / 2
        dx = (xx - px + N / 2) % N - N / 2
        d = np.sqrt(dx * dx + dy * dy).astype(np.float32)
        nd2 = np.where(d < d1, d1, np.minimum(d2, d))
        idx = np.where(d < d1, k, idx)
        d1 = np.minimum(d1, d)
        d2 = nd2
    return idx, d1, d2 - d1


def sulphur(v):
    """Crisp yellow crust (Block, 2026-12-28: the first one was one smooth
    stretched sheet with blurry dark spots): plates each a little different in
    tone, thin dark cracks between them, a warm orange stain here and there,
    tiny hard-edged pits and pale needle crystals, fine grain over all."""
    seed = 9500 + v * 47
    idx, _, gap = plates(seed, 34)
    r = rng(seed + 1)
    tone = r.random(34).astype(np.float32)[idx]
    lo = full(col(160, 142, 86))
    hi = full(col(198, 184, 124))
    img = mix(lo, hi, 0.2 + tone * 0.6)
    # Each plate is a little paler at its middle than at its rim.
    rim = np.clip(1.0 - gap / (6.0 * S), 0, 1)
    img = mix(img, full(col(150, 124, 58)), rim * 0.22)
    # A warm orange-ochre stain in patches, not a dark blob.
    stain = np.clip(band(seed + 2, 2, 5) * 0.5 + 0.1, 0, 1)
    img = mix(img, full(col(176, 128, 68)), stain * 0.28)
    # Pale mineral bloom (sinter-white) where the crust is oldest: breaks the yellow up.
    bloom = np.clip(band(seed + 6, 3, 4) * 1.1 - 0.15, 0, 1)
    img = mix(img, full(col(226, 220, 190)), bloom * 0.5)
    # Thin dark cracks along the plate walls.
    crack = np.clip(1.0 - gap / (0.7 * S), 0, 1) ** 1.5
    img = mix(img, full(col(96, 70, 30)), crack * 0.5)
    # Fine grain.
    g = rng(seed + 3).standard_normal((N, N)).astype(np.float32)[..., None] * 0.03
    img = img + g
    # Tiny hard-edged pits, a pixel or two across.
    yy, xx = np.mgrid[0:N, 0:N]
    pits = np.zeros((N, N), np.float32)
    for py, px in rng(seed + 4).random((9, 2)) * N:
        d = ((yy - py + N / 2) % N - N / 2) ** 2 + ((xx - px + N / 2) % N - N / 2) ** 2
        pits = np.maximum(pits, (d < (1.1 * S) ** 2).astype(np.float32))
    img = mix(img, full(col(74, 54, 26)), pits * 0.8)
    # Pale needle crystals: bright specks.
    speck = rng(seed + 5).random((N, N)) < 0.0035
    img[speck] = img[speck] * 0.3 + col(252, 240, 156) * 0.7
    return img


def side(crust, v, seed, stain_col, lip_px):
    """The dirt wall under a crust: a ragged lip of the crust colour along the
    top (a few px deep, edge wandering), a dark line under it, and the crust's
    stain bleeding a short way down the dirt, with some pale flecks in it."""
    dirt = load("dirt_%d" % (1 if v == 1 else 2))
    yy = np.mgrid[0:N, 0:N][0].astype(np.float32) + 0.5
    # Ragged lower edge of the lip: noise across the width, wrapping sideways.
    wob = band(seed, 3, 10)[0:1, :] * 0.6 + band(seed + 1, 6, 20)[0:1, :] * 0.4
    edge = np.broadcast_to(wob * 2.2 * S, (N, N)) + lip_px * S
    lip = np.clip((edge - yy) / (0.8 * S) + 0.5, 0, 1)
    # The lip is the crust's own texture, so top and side agree.
    streak = np.broadcast_to(np.clip(band(seed + 2, 4, 16)[0:1, :] * 0.5 + 0.5, 0, 1), (N, N))
    depth = (12.0 + 26.0 * streak) * S
    body = mix(dirt, full(stain_col), np.clip(1.0 - yy / depth, 0, 1) ** 1.3 * 0.6)
    img = mix(body, np.roll(crust, int(11 * S * v), 1), lip)
    # A darker line where the lip ends.
    shade = np.clip(1.0 - np.abs(yy - edge - 1.2 * S) / (2.2 * S), 0, 1)
    img = mix(img, img * 0.55, shade * (1.0 - lip) * 0.8)
    # Pale flecks of crust in the dirt below.
    r = rng(seed + 3).random((N, N))
    fleck = (r < 0.004) & (yy < 40 * S)
    img[fleck] = img[fleck] * 0.4 + col(220, 212, 170) * 0.6
    return img


def aniso(seed, kx_max, ky_max):
    """Wrapping noise that varies quickly across x (up to kx_max waves) and
    slowly down y (up to ky_max): tall streaks and layers."""
    w = rng(seed).standard_normal((N, N))
    f = np.fft.fft2(w)
    ky = np.abs(np.fft.fftfreq(N)[:, None] * N)
    kx = np.abs(np.fft.fftfreq(N)[None, :] * N)
    f[(kx > kx_max) | (ky > ky_max) | ((kx < 1) & (ky < 1))] = 0
    o = np.real(np.fft.ifft2(f))
    o -= o.mean()
    return o / o.std()


def mineral_side(crust, v, seed):
    """The wall of a sulphur block: sulphur-stained mineral all the way down,
    no dirt (Block, 2026-12-28): layered deposit in ochre and khaki, darker
    toward the foot, tall cracks, a few pale flecks, and a lip of the crust's
    own tone along the top so top and side agree."""
    yy = np.mgrid[0:N, 0:N][0].astype(np.float32) + 0.5
    # Tall plates (the crust's plates stretched down the wall), each its own tone.
    rows = (np.arange(N) * 0.4).astype(int)
    idx, _, gap = plates(seed, 26)
    idx = idx[rows]
    gap = gap[rows] * 2.0
    tone = rng(seed + 1).random(26).astype(np.float32)[idx]
    lo = full(col(138, 112, 52))
    hi = full(col(192, 168, 84))
    img = mix(lo, hi, 0.15 + tone * 0.7)
    # Crisp horizontal layers (the deposit laid down in stages).
    lay = aniso(seed + 2, 2, 14)
    img = mix(img, full(col(104, 78, 36)), np.clip(lay * 1.4 - 0.5, 0, 1) * 0.55)
    img = mix(img, full(col(206, 186, 108)), np.clip(-lay * 1.4 - 0.5, 0, 1) * 0.5)
    # Rust-brown staining toward the foot of the wall.
    foot = np.clip((yy / N - 0.4) / 0.6, 0, 1) ** 1.5
    img = mix(img, full(col(112, 76, 36)), foot * 0.35)
    # Dark cracks between the plates.
    img = mix(img, full(col(66, 48, 24)), np.clip(1.0 - gap / (1.0 * S), 0, 1) ** 1.3 * 0.7)
    # Fine grain, tiny pits and pale flecks.
    img = img + rng(seed + 3).standard_normal((N, N)).astype(np.float32)[..., None] * 0.03
    r = rng(seed + 4).random((N, N))
    pit = r < 0.0025
    img[pit] = col(60, 44, 24) * 0.7 + img[pit] * 0.3
    fl = r > 0.9965
    img[fl] = img[fl] * 0.4 + col(232, 222, 170) * 0.6
    # A lip of the crust along the top, its lower edge ragged.
    edge = np.broadcast_to((band(seed + 5, 3, 10)[0:1, :] * 2.0 + 5.0) * S, (N, N))
    lip = np.clip((edge - yy) / (0.8 * S) + 0.5, 0, 1)
    img = mix(img, np.roll(crust, int(11 * S * v), 1), lip)
    shade = np.clip(1.0 - np.abs(yy - edge - 1.2 * S) / (2.0 * S), 0, 1)
    return mix(img, img * 0.6, shade * (1.0 - lip) * 0.7)


for v in (1, 2):
    sin = sinter(v)
    sul = sulphur(v)
    save(sin, "sinter_crust_%d" % v)
    save(sul, "sulphur_crust_%d" % v)
    save(side(sin, v, 9700 + v * 13, col(190, 176, 140), 9), "sinter_side_%d" % v)
    save(mineral_side(sul, v, 9800 + v * 17), "sulphur_side_%d" % v)
