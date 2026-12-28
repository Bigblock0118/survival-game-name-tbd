"""Block textures for slate and the iron ores (Block, 2026-12-27; docs/roadmap/iron-ore-and-slate.md),
64 px per 1 m face in the style of docs/texture_style.md (flat light, seamless, restrained detail):
  slate_top, slate_side      dark blue-grey slate: a smooth split face on top; on the side, fine
                             steep cleavage lines leaning across the faint old bedding (shale's
                             side has flat bed lines, so the two read apart on a hillside)
  slate_rubble, dry_stone_slate, dry_stone_moss_slate, dry_stone_clay_slate
                             the shale versions' stones recoloured to slate, their moss and clay kept
  hematite_ore_top, _side    red-grey ironstone: on the side, beds of brighter red through dark
                             red-grey rock with steel-grey grains; on top, mottled red-grey
  hematite_ore_rubble        shale rubble's broken stones recoloured to ironstone, with grains
  limonite_ore_top, _side, _rubble
                             soft, rusty brown ore, earthy, with yellow-ochre patches and dark pits
Built on the game's own shale textures where it recolours, so the drawing style matches.
usage: python3 -I tools/ground/iron_slate_textures.py [OUT_DIR]   (from the repository root)"""
import sys
import numpy as np
from PIL import Image

BLK = "assets/textures/blocks"
OUT = sys.argv[1] if len(sys.argv) > 1 else BLK
N = 64


def rng(s):
    return np.random.default_rng(s)


def band(seed, lo, hi, sx=1.0, sy=1.0):
    """Wrapping noise with waves between lo and hi a tile; sx, sy stretch it."""
    w = rng(seed).standard_normal((N, N))
    f = np.fft.fft2(w)
    ky = np.fft.fftfreq(N)[:, None] * N * sy
    kx = np.fft.fftfreq(N)[None, :] * N * sx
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


def flecks(a, seed, count, cols, size=(1, 1)):
    r = rng(seed)
    for _ in range(count):
        x, y = int(r.integers(0, N)), int(r.integers(0, N))
        c = np.asarray(cols[int(r.integers(0, len(cols)))], np.float32) * float(r.uniform(0.94, 1.05))
        w, h = int(r.integers(size[0], size[1] + 1)), int(r.integers(size[0], size[1] + 1))
        for dx in range(w):
            for dy in range(h):
                a[(y + dy) % N, (x + dx) % N] = c
    return a


def lines(seed, step, lean, wob):
    """Fine wrapping lines a few pixels apart, leaning `lean` pixels across a tile (a whole
    number, so they wrap), wobbling a little: 1 on a line, 0 between."""
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    u = xx + yy * lean / N + band(seed, 1, 4) * wob
    d = np.abs(((u / step) % 1.0) - 0.5) * 2.0
    return np.clip(1.0 - d * 3.0, 0, 1)


SLATE = np.asarray((82, 88, 100), np.float32)


def slate():
    top = np.zeros((N, N, 3), np.float32) + SLATE
    top *= (1.0 + band(11, 2, 6) * 0.05)[..., None]
    top = mix(top, (70, 76, 88), lines(12, 9.0, 64, 1.2) * 0.35)   # faint streaks on the split face
    save("slate_top", top)
    side = np.zeros((N, N, 3), np.float32) + SLATE
    side *= (1.0 + band(13, 2, 6, sx=3.0) * 0.05)[..., None]
    side = mix(side, (90, 94, 104), np.clip(band(14, 1, 3, sx=8.0) * 0.5, 0, 1) * 0.4)   # old bedding, faint and flat
    side = mix(side, (64, 70, 82), lines(15, 6.0, 12, 0.35) ** 2 * 0.6)   # steep cleavage lines
    side = mix(side, (100, 106, 118), lines(15, 6.0, 12, 0.35)[:, list(range(2, N)) + [0, 1]] ** 2 * 0.2)
    save("slate_side", side)


def recolour(src, dst, target, grain=None, seed=0, sat_max=0.12):
    """src's grey stones moved to target's tone (luminance kept relative), coloured pixels (moss,
    clay, mortar) left as they are; grain = (count, colours) adds small grains on the stones."""
    a = load(src)
    mx, mn = a.max(-1), a.min(-1)
    sat = (mx - mn) / np.maximum(mx, 1.0)
    lum = a.mean(-1)
    stone = sat < sat_max
    ref = lum[stone].mean()
    t = np.asarray(target, np.float32)
    out = a.copy()
    out[stone] = (t[None, :] * (lum[stone] / ref)[:, None])
    if grain:
        g = flecks(out.copy(), seed, grain[0], grain[1])
        keep = stone & (lum > ref * 0.85)   # grains only on stone faces, not in the dark joints
        out[keep] = g[keep]
    save(dst, out)


def hematite():
    base = np.asarray((100, 66, 62), np.float32)
    side = np.zeros((N, N, 3), np.float32) + base
    side *= (1.0 + band(21, 2, 6) * 0.06)[..., None]
    beds = band(22, 2, 4, sx=10.0)   # beds lying flat, wandering a little
    side = mix(side, (132, 60, 48), np.clip(beds * 0.9 - 0.2, 0, 1) * 0.8)
    side = mix(side, (84, 60, 60), np.clip(-beds * 0.8 - 0.4, 0, 1) * 0.6)
    side = flecks(side, 23, 60, [(86, 86, 94), (96, 96, 104)])
    side = flecks(side, 24, 5, [(164, 162, 168)])
    save("hematite_ore_side", side)
    top = np.zeros((N, N, 3), np.float32) + base
    top *= (1.0 + band(25, 2, 6) * 0.06)[..., None]
    top = mix(top, (126, 62, 50), np.clip(band(26, 2, 5) * 0.8 - 0.1, 0, 1) * 0.7)
    top = flecks(top, 27, 60, [(86, 86, 94), (96, 96, 104)])
    top = flecks(top, 28, 5, [(164, 162, 168)])
    save("hematite_ore_top", top)
    recolour("shale_rubble", "hematite_ore_rubble", (104, 68, 62), grain=(60, [(86, 86, 94), (132, 60, 48)]), seed=29)


def limonite():
    base = np.asarray((134, 74, 44), np.float32)
    for name, seed, sx in (("limonite_ore_top", 31, 1.0), ("limonite_ore_side", 35, 3.0)):
        a = np.zeros((N, N, 3), np.float32) + base
        a *= (1.0 + band(seed, 2, 7, sx=sx) * 0.07)[..., None]
        a = mix(a, (178, 126, 60), np.clip(band(seed + 1, 2, 5, sx=sx) * 0.9 - 0.5, 0, 1) * 0.8)   # ochre patches
        a = mix(a, (100, 66, 42), np.clip(-band(seed + 2, 3, 8) * 0.8 - 0.3, 0, 1) * 0.6)
        a = flecks(a, seed + 3, 50, [(86, 54, 32), (76, 48, 30)], size=(1, 2))   # pits
        save(name, a)
    recolour("shale_rubble", "limonite_ore_rubble", (134, 74, 44), grain=(60, [(178, 126, 60), (86, 56, 36)]), seed=39)


if __name__ == "__main__":
    slate()
    recolour("shale_rubble", "slate_rubble", (78, 84, 96))
    recolour("dry_stone_shale", "dry_stone_slate", (80, 86, 98))
    recolour("dry_stone_moss_shale", "dry_stone_moss_slate", (80, 86, 98))
    recolour("dry_stone_clay_shale", "dry_stone_clay_slate", (80, 86, 98))
    hematite()
    limonite()
