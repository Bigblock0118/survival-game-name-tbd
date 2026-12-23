"""Ground textures for the fen and bog (Block's biome plan, number 2,
docs/roadmap/biomes.md; started by Kyle, 2026-12-23), 64 px per 1 m face in
the style of docs/texture_style.md (flat light, seamless, restrained detail):
  bog_moss_top_*  the raised bog's living skin: a lumpy carpet of bog moss
                  cushions, yellow-green with ochre and wine-red hummocks and
                  dark wet hollows between them
  bog_moss_side   that carpet's fringe hanging over a cut peat face
Built on the moor's peat_side (tools/ground/moor_textures.py), so the peat
under the moss is the same peat.
usage: python3 -I tools/ground/bog_textures.py BLOCK_DIR [OUT_DIR]"""
import sys
import numpy as np
from PIL import Image

BLK = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else BLK
N = 64


def rng(s):
    return np.random.default_rng(s)


def band(seed, lo, hi, n=N):
    """Wrapping noise with waves between lo and hi a tile."""
    w = rng(seed).standard_normal((n, n))
    f = np.fft.fft2(w)
    ky = np.fft.fftfreq(n)[:, None] * n
    kx = np.fft.fftfreq(n)[None, :] * n
    k = np.sqrt(kx ** 2 + ky ** 2)
    f[(k < lo) | (k > hi)] = 0
    o = np.real(np.fft.ifft2(f))
    o -= o.mean()
    return o / o.std()


def save(name, a):
    Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), "RGB").save("%s/%s.png" % (OUT, name))
    print("wrote", name)


def mix(a, b, t):
    return a + (np.asarray(b, np.float32) - a) * t[..., None]


def moss(seed):
    a = np.zeros((N, N, 3), np.float32) + np.asarray((112, 122, 60), np.float32)
    a = mix(a, (150, 134, 66), np.clip(band(seed, 1, 3) * 0.5 + 0.2, 0, 1) * 0.7)          # ochre cushions
    a = mix(a, (128, 60, 54), np.clip(band(seed + 1, 1, 3) * 0.6 - 0.25, 0, 1) * 0.85)     # wine-red hummocks
    a = mix(a, (88, 110, 56), np.clip(band(seed + 2, 2, 5) * 0.5, 0, 1) * 0.5)             # fresh green
    lump = band(seed + 3, 5, 10)                                                           # the cushions' round backs
    a *= (0.9 + 0.14 * np.clip(lump, -1.5, 1.5))[..., None]
    a = mix(a, (52, 50, 34), np.clip(-lump - 1.1, 0, 1) * 0.9)                             # wet gaps between them
    a *= (1.0 + band(seed + 4, 14, 30) * 0.05)[..., None]                                  # the moss heads' grain
    return a


def top(v):
    a = moss(200 + v * 10)
    r = rng(230 + v)
    for _ in range(10):                                  # a dead sedge blade or two lying on it
        x, y, ln = int(r.integers(0, N)), int(r.integers(0, N)), int(r.integers(3, 7))
        dx, dy = (1, 0) if r.random() < 0.5 else (1, 1)
        c = np.asarray((176, 158, 104), np.float32) * float(r.uniform(0.85, 1.05))
        for d in range(ln):
            a[(y + d * dy) % N, (x + d * dx) % N] = c
    save("bog_moss_top_%d" % v, a)


def side():
    p = np.asarray(Image.open("%s/peat_side.png" % BLK).convert("RGB")).astype(np.float32)
    m = moss(260)
    edge = 9 + np.round(band(261, 2, 9)[0] * 2.5).astype(int)      # a ragged hanging fringe
    a = p.copy()
    for x in range(N):
        e = int(np.clip(edge[x], 5, 14))
        a[:e, x] = m[:e, x]
        a[e:e + 2, x] = m[e:e + 2, x] * 0.6               # its shadow on the peat
    save("bog_moss_side", a)


for v in (1, 2):
    top(v)
side()
