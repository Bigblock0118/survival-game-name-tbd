"""Ground textures for the granite moor (Block's biome plan, 2026-12-23,
docs/roadmap/biomes.md), 64 px per 1 m face in the style of
docs/texture_style.md (flat light, seamless, restrained detail):
  heath_top_*  the moor's thin turf: short wiry growth, darker and browner
               than the plains' grass, with moss-green and bronze patches,
               a few spent-heather flecks and pale lichen specks
  heath_side   that turf's fringe over the game's own dirt
  peat_top_*   bare wet blanket peat: near-black brown, a few moss flecks
  peat_side    a cut peat face: dark fibrous layers lying flat, root threads
  cut_peat     loosened peat: cut turves lying in rough courses
  heather_bed  a bed of heather laid tips up: dark sprigs, spent flower flecks
  bracken_bed  a bed of bracken fronds: green and bronze fronds lying crosswise
Built on the game's own grass_top, grass_side and dirt textures so the
drawing style and the soil under the turf match.
usage: python3 -I tools/ground/moor_textures.py BLOCK_DIR [OUT_DIR]"""
import sys
import numpy as np
from PIL import Image

BLK = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else BLK
N = 64


def rng(s):
    return np.random.default_rng(s)


def band(seed, lo, hi, n=N, sx=1.0, sy=1.0):
    """Wrapping noise with waves between lo and hi a tile; sx, sy stretch it."""
    w = rng(seed).standard_normal((n, n))
    f = np.fft.fft2(w)
    ky = np.fft.fftfreq(n)[:, None] * n * sy
    kx = np.fft.fftfreq(n)[None, :] * n * sx
    k = np.sqrt(kx ** 2 + ky ** 2)
    f[(k < lo) | (k > hi)] = 0
    o = np.real(np.fft.ifft2(f))
    o -= o.mean()
    return o / o.std()


def load(name):
    return np.asarray(Image.open("%s/%s.png" % (BLK, name)).convert("RGB")).astype(np.float32)


def save(name, a):
    Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), "RGB").save("%s/%s.png" % (OUT, name))
    print("wrote", name)


def mix(a, b, t):
    return a + (np.asarray(b, np.float32) - a) * t[..., None]


def flecks(a, seed, count, cols, size=(1, 2)):
    r = rng(seed)
    for _ in range(count):
        x, y = int(r.integers(0, N)), int(r.integers(0, N))
        c = np.asarray(cols[int(r.integers(0, len(cols)))], np.float32) * float(r.uniform(0.92, 1.06))
        w, h = int(r.integers(size[0], size[1] + 1)), int(r.integers(size[0], size[1] + 1))
        for dx in range(w):
            for dy in range(h):
                a[(y + dy) % N, (x + dx) % N] = c
    return a


def heath_colour(lum, seed):
    """The turf's colours laid over a grass drawing's light and dark (lum 0-1
    about 0.5): olive-brown, with broad bronze and moss patches."""
    base = np.zeros((N, N, 3), np.float32) + np.asarray((88, 86, 52), np.float32)
    base = mix(base, (98, 76, 54), np.clip(band(seed, 1, 3) * 0.5 + 0.35, 0, 1) * 0.75)      # bronze
    base = mix(base, (74, 92, 50), np.clip(band(seed + 1, 1, 4) * 0.5 + 0.1, 0, 1) * 0.6)     # moss green
    base = mix(base, (70, 60, 48), np.clip(band(seed + 2, 3, 8) * 0.5 - 0.1, 0, 1) * 0.55)    # dark stems
    return base * (0.74 + 0.52 * lum[..., None]) * np.asarray((0.84, 0.86, 0.86), np.float32)


def heath_top(v):
    g = load("grass_top_%d" % v)
    lum = g.mean(axis=2)
    lum = (lum - lum.mean()) / (4 * lum.std()) + 0.5
    a = heath_colour(np.clip(lum, 0, 1), 40 + v * 10)
    a = flecks(a, 50 + v, 26, [(120, 92, 104), (108, 84, 92), (132, 104, 112)])     # spent heather
    a = flecks(a, 60 + v, 12, [(146, 150, 124), (134, 140, 116)], size=(1, 1))      # lichen
    save("heath_top_%d" % v, a)


def heath_side():
    s = load("grass_side")
    green = (s[..., 1] > s[..., 0] * 1.04) & (s[..., 1] > s[..., 2] * 1.2)
    lum = s.mean(axis=2)
    gl = lum[green]
    l2 = np.clip((lum - gl.mean()) / (4 * gl.std()) + 0.5, 0, 1)
    h = heath_colour(l2, 50)
    a = np.where(green[..., None], h, s)
    save("heath_side", a)


def peat_top(v):
    a = np.zeros((N, N, 3), np.float32) + np.asarray((50, 37, 28), np.float32)
    a = mix(a, (36, 27, 22), np.clip(band(70 + v, 1, 4) * 0.5 + 0.3, 0, 1) * 0.8)            # wet hollows
    a = mix(a, (72, 54, 38), np.clip(band(80 + v, 2, 7) * 0.5 - 0.15, 0, 1) * 0.7)            # drier crumbs
    a *= (1.0 + band(90 + v, 10, 30) * 0.05)[..., None]
    a = flecks(a, 100 + v, 16, [(98, 76, 50), (112, 88, 58)], size=(1, 2))                    # root and stem ends
    a = flecks(a, 110 + v, 9, [(92, 104, 56), (120, 70, 58)], size=(1, 2))                    # bog moss, green and red
    save("peat_top_%d" % v, a)


def peat_side():
    a = np.zeros((N, N, 3), np.float32) + np.asarray((54, 40, 30), np.float32)
    lay = band(120, 2, 14, sx=0.12)                      # flat-lying layers
    a = mix(a, (34, 26, 21), np.clip(lay * 0.5 + 0.3, 0, 1) * 0.75)
    a = mix(a, (80, 60, 42), np.clip(band(121, 3, 18, sx=0.18) * 0.5 - 0.2, 0, 1) * 0.8)
    a *= (1.0 + band(122, 10, 30) * 0.05)[..., None]
    r = rng(123)
    for _ in range(22):                                  # root threads, lying along the layers
        x, y, ln = int(r.integers(0, N)), int(r.integers(0, N)), int(r.integers(3, 9))
        c = np.asarray((104, 82, 54), np.float32) * float(r.uniform(0.85, 1.1))
        for d in range(ln):
            a[(y + (d // 4) * int(r.integers(0, 2))) % N, (x + d) % N] = c
    save("peat_side", a)


def cut_peat():
    a = np.zeros((N, N, 3), np.float32) + np.asarray((50, 37, 28), np.float32)
    a = mix(a, (36, 27, 22), np.clip(band(130, 2, 6) * 0.5 + 0.2, 0, 1) * 0.7)
    a = mix(a, (76, 57, 40), np.clip(band(131, 3, 12, sx=0.3) * 0.5 - 0.2, 0, 1) * 0.7)
    a *= (1.0 + band(132, 10, 30) * 0.05)[..., None]
    r = rng(133)
    for row in range(4):                                 # the gaps between turves, in staggered courses
        y = row * 16
        a[y % N, :] *= 0.6
        a[(y + 1) % N, :] *= 0.82
        off = int(r.integers(0, 16))
        for x in range(off, N + off, 21):
            a[y:y + 16, x % N] *= 0.62
    a = flecks(a, 134, 14, [(98, 76, 50), (112, 88, 58)], size=(1, 2))
    save("cut_peat", a)


def bed(name, seed, base, cols, fleck_cols, fleck_n):
    """A heap of sprigs or fronds seen from above: short strokes lying every way."""
    a = np.zeros((N, N, 3), np.float32) + np.asarray(base, np.float32)
    a = mix(a, cols[0], np.clip(band(seed, 2, 6) * 0.5 + 0.2, 0, 1) * 0.6)
    r = rng(seed + 1)
    for _ in range(260):
        x, y, ln = int(r.integers(0, N)), int(r.integers(0, N)), int(r.integers(3, 8))
        dx, dy = [(1, 0), (0, 1), (1, 1), (1, -1)][int(r.integers(0, 4))]
        c = np.asarray(cols[int(r.integers(0, len(cols)))], np.float32) * float(r.uniform(0.8, 1.12))
        for d in range(ln):
            a[(y + dy * d) % N, (x + dx * d) % N] = c
    a *= (1.0 + band(seed + 2, 4, 12) * 0.07)[..., None]
    a = flecks(a, seed + 3, fleck_n, fleck_cols, size=(1, 2))
    save(name, a)


for v in (1, 2):
    heath_top(v)
    peat_top(v)
heath_side()
peat_side()
cut_peat()
bed("heather_bed", 140, (58, 62, 48), [(70, 88, 58), (84, 66, 50), (60, 78, 52), (96, 76, 56)], [(150, 96, 144), (132, 84, 128), (166, 116, 156)], 70)
bed("bracken_bed", 150, (64, 82, 44), [(88, 128, 56), (74, 112, 48), (122, 108, 58), (102, 142, 64)], [(150, 122, 64), (136, 108, 56)], 24)
