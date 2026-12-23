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
import runpy
from pathlib import Path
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


runpy.run_path(str(Path(__file__).with_name("moor_ground_art.py")), run_name="__main__")
bed("heather_bed", 140, (58, 62, 48), [(70, 88, 58), (84, 66, 50), (60, 78, 52), (96, 76, 56)], [(150, 96, 144), (132, 84, 128), (166, 116, 156)], 70)
bed("bracken_bed", 150, (64, 82, 44), [(88, 128, 56), (74, 112, 48), (122, 108, 58), (102, 142, 64)], [(150, 122, 64), (136, 108, 56)], 24)
