"""Trail ground textures (Block, 2026-12-20: trampled paths get their own look,
not plain dirt). Three wear stages, two variants each, 64 px per 1 m face in
the style of docs/texture_style.md (flat light, seamless, restrained detail):
  trodden_grass_*  grass pressed flat: blades lying down, paler crushed
                   streaks, bits of earth showing through
  trail_earth_*    a worn bare path: dusty compacted earth, lighter and
                   greyer than dug dirt, few pebbles, faint hoof and foot
                   prints, a little dry grass litter
  packed_earth_*   hard packed ground: pale smooth crust, pebbles pressed
                   flush, hairline cracks
Built on the game's own grass_top and dirt textures so the colours match.
Directional (Block, 2026-12-21, question 1223): every texture is drawn with the
way of the path along +x (east): footprints and hoof prints in a line, dust
and polish streaking along it, blades lying along it, litter kicked along it.
The block shader turns a top a quarter on a path that runs along z
(ChunkMesher.TURN_CODE), so one drawing serves both ways.
Diagonal paths (Block, 2026-12-21, question 1404 (b)): with ANGLE=45 in the
environment every texture is drawn with the way of the path along the
south-east diagonal instead, features laid so the 64 px tile still wraps
seamlessly, and written as <name>_diag.png (a path running south-west to
north-east is the same drawing mirrored by the shader).
usage: [ANGLE=45] python3 -I tools/ground/trail_textures.py BLOCK_DIR [OUT_DIR]"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw

BLK = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else BLK
S = 4
N = 64 * S
ANG = np.radians(float(os.environ.get("ANGLE", "0")))   # way of the path (0 = east, 45 = south-east)
SUFFIX = "_diag" if ANG else ""


def rng(s):
    return np.random.default_rng(s)


def band(seed, lo, hi, n=N):
    w = rng(seed).standard_normal((n, n))
    f = np.fft.fft2(w)
    ky = np.fft.fftfreq(n)[:, None] * n
    kx = np.fft.fftfreq(n)[None, :] * n
    k = np.sqrt(kx ** 2 + ky ** 2)
    f[(k < lo) | (k > hi)] = 0
    o = np.real(np.fft.ifft2(f))
    o -= o.mean()
    return o / o.std()


def streak(seed, kx_max, ky_lo, ky_hi, n=N):
    """Noise stretched along x: few waves along x (up to kx_max), many across
    (ky_lo..ky_hi), wrapping, so it tiles and reads as streaks running east-west."""
    w = rng(seed).standard_normal((n, n))
    f = np.fft.fft2(w)
    ky = np.fft.fftfreq(n)[:, None] * n
    kx = np.fft.fftfreq(n)[None, :] * n
    # waves along the path (up to kx_max) and across it (ky_lo..ky_hi)
    ka = kx * np.cos(ANG) + ky * np.sin(ANG)
    kc = -kx * np.sin(ANG) + ky * np.cos(ANG)
    f[(np.abs(ka) > kx_max) | (np.abs(kc) < ky_lo) | (np.abs(kc) > ky_hi)] = 0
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


def disc(cy, cx, ry, rx, rot):
    yy, xx = np.mgrid[0:N, 0:N] + 0.5
    dy = (yy - cy + N / 2) % N - N / 2
    dx = (xx - cx + N / 2) % N - N / 2
    c, s = np.cos(rot), np.sin(rot)
    u = (dx * c + dy * s) / rx
    v = (-dx * s + dy * c) / ry
    return np.sqrt(u * u + v * v)


def strokes(img, seed, count, length, width, colors, angle=None, spread=0.35, alpha=1.0):
    """Wrap-around strokes (grass blades) drawn on a 3x3 canvas."""
    r = rng(seed)
    base = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB")
    big = Image.new("RGB", (N * 3, N * 3))
    for a in range(3):
        for b in range(3):
            big.paste(base, (a * N, b * N))
    over = big.copy()
    d = ImageDraw.Draw(over)
    for _ in range(count):
        x, y = r.random() * N, r.random() * N
        ang = r.uniform(0, 2 * np.pi) if angle is None else angle + r.normal(0, spread)
        L = r.uniform(*length)
        w = r.uniform(*width)
        c = colors[r.integers(len(colors))]
        c = tuple(int(v * 255 * r.uniform(0.94, 1.06)) for v in c)
        # a blade bends a little as it lies
        bend = r.normal(0, 0.25)
        pts = []
        for t in np.linspace(0, 1, 5):
            a2 = ang + bend * t
            pts.append((x + N + np.cos(a2) * L * t, y + N + np.sin(a2) * L * t))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d.line([(px + ox, py + oy) for px, py in pts], fill=c, width=max(1, int(round(w))))
    out = Image.blend(big, over, alpha)
    return np.asarray(out.crop((N, N, 2 * N, 2 * N))).astype(np.float32) / 255


def down(img):
    h = img.reshape(64, S, 64, S, -1).mean((1, 3))
    blur = (np.roll(h, 1, 0) + np.roll(h, -1, 0) + np.roll(h, 1, 1) + np.roll(h, -1, 1)) / 4
    return np.clip(h + (h - blur) * 0.25, 0, 1)


def save(img, name):
    a = (np.clip(down(img), 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGB").save(os.path.join(OUT, name + SUFFIX + ".png"))
    print(name, np.round(a.reshape(-1, 3).mean(0)))


def smooth_dirt(seed):
    """The game's dirt with its loose pebbles worn away: its own colour field,
    blurred, so trail earth matches dug dirt but reads as a surface."""
    d = load("dirt_1" if seed % 2 else "dirt_2")
    lum = d @ np.array([0.3, 0.59, 0.11])
    keep = np.abs(lum - np.median(lum)) < 0.05
    base = d.reshape(-1, 3)[keep.reshape(-1)].mean(0)
    return base


# Trail earth: dusty and compacted, lighter and greyer than dug dirt.
TRAIL = col(104, 82, 61)
DUST = col(122, 101, 79)
DARK = col(78, 58, 41)
PACK = col(112, 92, 71)


def prints(img, seed, n_hoof, n_foot, tone):
    """Faint pressed prints: cloven hooves (deer, boar) and a bare foot or two,
    a slightly darker flat tone (no shading)."""
    r = rng(seed)
    for i in range(n_hoof):
        cy, cx = r.random(2) * N
        rot = r.uniform(0, 2 * np.pi)
        sz = r.uniform(4.5, 6.5) * S          # 7-10 cm hoof at 64 px/m
        for side in (-1, 1):
            ox = np.cos(rot + np.pi / 2) * side * sz * 0.3
            oy = np.sin(rot + np.pi / 2) * side * sz * 0.3
            m = disc(cy + oy, cx + ox, sz * 0.24, sz * 0.5, rot)
            img = mix(img, img * tone, np.clip((1 - m) * 4, 0, 1) * 0.9)
    for i in range(n_foot):
        cy, cx = r.random(2) * N
        rot = r.uniform(0, 2 * np.pi)
        L = r.uniform(15, 17) * S / 2          # half a 25 cm foot
        heel = disc(cy - np.sin(rot) * L * 0.55, cx - np.cos(rot) * L * 0.55, L * 0.28, L * 0.34, rot)
        ball = disc(cy + np.sin(rot) * L * 0.25, cx + np.cos(rot) * L * 0.25, L * 0.36, L * 0.5, rot)
        m = np.minimum(heel, ball)
        img = mix(img, img * (tone + 0.04), np.clip((1 - m) * 3, 0, 1) * 0.75)
    return img


def walk_prints(img, seed, kind, tone):
    """A line of prints running along +x, one stride apart, alternating a
    little either side of the middle (the way a walker or a deer goes):
    kind "foot": a bare foot, heel behind, toes ahead; kind "hoof": the pair of
    a cloven hoof, points ahead. Two a metre, so the line carries on across
    block after block."""
    r = rng(seed)
    period = N if not ANG else N * np.sqrt(2)
    for i in range(2):
        # along: how far along the path through the tile's middle (one wrap
        # is a metre along east, 1.41 m along the diagonal); across: either side
        along = (0.18 + 0.5 * i + r.uniform(-0.03, 0.03)) * period
        side = -1 if i % 2 == 0 else 1
        across = side * 0.11 * N + r.uniform(-0.02, 0.02) * N
        cx = N / 2 + (along - period / 2) * np.cos(ANG) - across * np.sin(ANG)
        cy = N / 2 + (along - period / 2) * np.sin(ANG) + across * np.cos(ANG)
        rot = ANG + r.normal(0, 0.12)                 # pointing along the path, give or take
        if kind == "foot":
            L = r.uniform(15, 17) * S / 2
            heel = disc(cy - np.sin(rot) * L * 0.55, cx - np.cos(rot) * L * 0.55, L * 0.28, L * 0.34, rot)
            ball = disc(cy + np.sin(rot) * L * 0.25, cx + np.cos(rot) * L * 0.25, L * 0.36, L * 0.5, rot)
            m = np.minimum(heel, ball)
            img = mix(img, img * (tone + 0.04), np.clip((1 - m) * 3, 0, 1) * 0.8)
        else:
            sz = r.uniform(5.0, 6.5) * S
            for sd in (-1, 1):
                oy = np.cos(rot) * sd * sz * 0.3
                ox = np.sin(rot) * -sd * sz * 0.3
                m = disc(cy + oy, cx + ox, sz * 0.2, sz * 0.5, rot)
                img = mix(img, img * tone, np.clip((1 - m) * 4, 0, 1) * 0.9)
    return img


def pebbles(img, seed, count, rmin, rmax, colors, alpha):
    r = rng(seed)
    for i in range(count):
        cy, cx = r.random(2) * N
        rr = r.uniform(rmin, rmax)
        m = disc(cy, cx, rr * r.uniform(0.6, 1), rr, r.uniform(0, np.pi))
        c = col(*colors[r.integers(len(colors))]) * r.uniform(0.92, 1.05)
        img = mix(img, c, np.clip((1 - m) * 3, 0, 1) * alpha)
    return img


def trail_earth(seed):
    lo = band(seed, 1, 3)
    mid = band(seed + 1, 3, 8)
    img = mix(TRAIL * 0.93, TRAIL * 1.06, 0.5 + lo * 0.18 + mid * 0.07)
    # smoother, dustier worn patches where feet land most
    img = mix(img, DUST, np.clip(band(seed + 2, 2, 5) - 0.5, 0, 1) * 0.35)
    # a touch of darker, damper earth in low spots
    img = mix(img, DARK, np.clip(-band(seed + 3, 2, 5) - 0.9, 0, 1) * 0.3)
    img = img * (1 + band(seed + 4, 24, 64)[..., None] * 0.02)          # fine grain
    # dust drawn out along the way people and animals walk
    img = mix(img, DUST, np.clip(streak(seed + 9, 2, 6, 24) * 0.5 + 0.1, 0, 1) * 0.3)
    img = walk_prints(img, seed + 5, "foot" if seed % 2 else "hoof", 0.76)
    img = pebbles(img, seed + 6, 14, 4, 9, [[124, 112, 98], [96, 84, 72], [138, 124, 108]], 0.85)
    grit = band(seed + 7, 28, 64)
    img = mix(img, col(130, 112, 92), np.clip(grit - 2.0, 0, 1) * 0.6)
    img = mix(img, col(70, 52, 37), np.clip(-grit - 2.1, 0, 1) * 0.5)
    # dry grass and leaf litter kicked along the path: a few short pale bits, lying east-west
    img = strokes(img, seed + 8, 12, (4 * S, 8 * S), (3, 4.5), [col(136, 118, 86), col(120, 104, 74), col(146, 128, 96)], angle=ANG, spread=0.3, alpha=0.65)
    return img


def trodden_grass(seed):
    g = load("grass_top_1" if seed % 2 else "grass_top_2")
    # pressed flat: the blades lose their upright light and dark, go a little
    # paler and yellower where crushed
    lum = g.mean(2, keepdims=True)
    g = g * 0.55 + lum * 0.45 * np.array([1.08, 1.06, 0.82]) + (g - g.mean((0, 1))) * -0.05
    crush = np.clip(band(seed, 2, 6) * 0.6 + band(seed + 1, 6, 14) * 0.4, -2, 2)
    g = mix(g, col(118, 116, 72), np.clip(crush - 0.2, 0, 1) * 0.35)
    # earth showing through where it is worn thin
    earth = trail_earth(seed + 40)
    thin = band(seed + 2, 2, 7) * 0.7 + band(seed + 3, 8, 20) * 0.3
    g = mix(g, earth, np.clip((thin - 0.45) * 2.5, 0, 1) * 0.9)
    # blades lying down, mostly one way, some across
    ang = ANG   # lying along the path, east-west (turned by the shader on a path running north-south)
    g = strokes(g, seed + 4, 90, (6 * S, 12 * S), (3, 5),
        [col(112, 124, 66), col(98, 110, 56), col(136, 134, 82), col(78, 90, 46)], angle=ang, spread=0.3, alpha=0.85)
    g = strokes(g, seed + 5, 30, (5 * S, 10 * S), (3, 4.5), [col(146, 138, 88), col(120, 120, 70)], angle=ANG, spread=0.6, alpha=0.7)
    return g


def voronoi_edges(seed, cells, warp):
    """Distance to the nearest cell border (wrap-around), for crust cracks."""
    r = rng(seed)
    pts = r.random((cells, 2)) * N
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) + 0.5
    yy = yy + band(seed + 100, 2, 8) * warp
    xx = xx + band(seed + 101, 2, 8) * warp
    d1 = np.full((N, N), 1e9, np.float32)
    d2 = d1.copy()
    for py, px in pts:
        dy = np.abs(yy - py) % N
        dy = np.minimum(dy, N - dy)
        dx = np.abs(xx - px) % N
        dx = np.minimum(dx, N - dx)
        d = np.sqrt(dx * dx + dy * dy)
        m = d < d1
        d2 = np.where(m, d1, np.minimum(d2, d))
        d1 = np.where(m, d, d1)
    return d2 - d1


def packed_earth(seed):
    lo = band(seed, 1, 3)
    img = mix(PACK * 0.94, PACK * 1.05, 0.5 + lo * 0.16 + band(seed + 1, 3, 7) * 0.05)
    img = img * (1 + band(seed + 2, 24, 64)[..., None] * 0.012)     # smooth crust
    # polished pale streaks where it is walked hardest
    img = mix(img, col(128, 110, 88), np.clip(band(seed + 3, 1, 4) - 0.6, 0, 1) * 0.3)
    img = mix(img, col(130, 112, 90), np.clip(streak(seed + 9, 2, 5, 20) * 0.6 + 0.15, 0, 1) * 0.28)
    # pebbles pressed flush into the crust
    img = pebbles(img, seed + 4, 18, 4, 10, [[132, 120, 106], [110, 98, 86], [146, 134, 118]], 0.85)
    # hairline cracks of dry, pressed ground
    # a few faint hairline cracks (not a paving pattern)
    ed = voronoi_edges(seed + 5, 5, 6.0)
    gaps = np.clip(band(seed + 8, 1, 3) * 0.6 + 0.6, 0, 1)   # cracks fade out in places
    img = mix(img, col(88, 70, 53), np.clip((2.6 - ed) / 1.4, 0, 1) * 0.5 * gaps)
    # each crust plate a shade apart
    img = img * (1 + band(seed + 6, 4, 10)[..., None] * 0.015)
    img = walk_prints(img, seed + 7, "foot" if seed % 2 else "hoof", 0.84)
    return img


for k, s in {"trodden_grass_1": 11, "trodden_grass_2": 12}.items():
    save(trodden_grass(s), k)
for k, s in {"trail_earth_1": 21, "trail_earth_2": 22}.items():
    save(trail_earth(s), k)
for k, s in {"packed_earth_1": 31, "packed_earth_2": 32}.items():
    save(packed_earth(s), k)
