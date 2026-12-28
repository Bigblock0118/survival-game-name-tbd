"""Ground, stone and dry stone block faces drawn from shapes (Block, 2026-12-28):

1. "Macro shapes first, noise last": clods and root wisps in dirt and subsoil,
   clusters of angular facets in granite, bedding planes and fracture lines in
   limestone, fitted stone courses in dry stone walls, and only then fine grain.
2. "Never darken with pure black or lighten with pure white": shade() shifts
   shadows cooler and highlights warmer.
3. "Readability at 3 distances": contrast stays low on small things, so nothing
   makes a dot grid on a hillside (check with --check OUT.png).

Each face is drawn at 256 px and scaled down to 64 px. The alpha channel is
height, for the block shader: 255 is the block's outer surface, lower is deeper
(255 everywhere means "no height given"). Colour is not multiplied by alpha.

Faces the shader may turn and mirror per block (dirt, subsoil, granite,
gravel, limestone top) keep their outer 2 pixels plain: no pebble, root or crack is cut
at a tile's edge, so any side can meet any other.

usage (repository root, needs numpy and Pillow):
  python3 -I tools/ground/macro_textures.py SRC_DIR [OUT_DIR] [--check SHEET.png]
SRC_DIR holds the earlier assets/textures/blocks: the grass, forest floor,
heath, trail and packed earth sides keep their top fringe from it and get the
new dirt underneath. OUT_DIR defaults to assets/textures/blocks."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

args = [a for a in sys.argv[1:]]
CHECK = None
if "--check" in args:
    i = args.index("--check")
    CHECK = args[i + 1]
    del args[i:i + 2]
SRC = args[0]
OUT = args[1] if len(args) > 1 else "assets/textures/blocks"

S = 256          # drawing size
F = 4            # 256 -> 64
EDGE = 12        # 3 px at 64: no feature of a turnable face reaches into this
YY, XX = np.mgrid[0:S, 0:S].astype(np.float32)


def rng(seed):
    return np.random.default_rng(seed)


def band(seed, lo, hi):
    """Wrapping noise with waves between lo and hi per tile, unit variance."""
    w = rng(seed).standard_normal((S, S))
    f = np.fft.fft2(w)
    ky = np.fft.fftfreq(S)[:, None] * S
    kx = np.fft.fftfreq(S)[None, :] * S
    k = np.sqrt(kx ** 2 + ky ** 2)
    f[(k < lo) | (k > hi)] = 0
    o = np.real(np.fft.ifft2(f))
    o -= o.mean()
    return (o / o.std()).astype(np.float32)


def grain(seed, amp):
    """Fine grain: one value per final pixel, soft."""
    g = rng(seed).standard_normal((64, 64)).astype(np.float32)
    g = (g * 2 + np.roll(g, 1, 0) + np.roll(g, 1, 1)) / 4
    g /= g.std()
    return np.repeat(np.repeat(g, F, 0), F, 1) * amp


def wrapd(a, c):
    """Signed wrapping distance a - c."""
    return (a - c + S / 2) % S - S / 2


def down(a):
    s = a.shape
    return a.reshape(64, F, 64, F, *s[2:]).mean((1, 3))


def blur3(a):
    return sum(np.roll(a, (dy, dx), (0, 1)) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + np.asarray(b, np.float32) * t


def shade(base, v, cool, warm):
    """Colour `base` (sRGB 0-255) lit by v (in levels of brightness, negative is
    shadow). Shadows move toward `cool`, highlights toward `warm` (small
    per-channel shifts per 30 levels), never toward black or white."""
    base = np.asarray(base, np.float32)
    lum = float(base @ (0.3, 0.59, 0.11))
    k = 1.0 + v / max(lum, 30.0)
    out = base * k[..., None]
    out = out + np.clip(-v / 30, 0, 1.5)[..., None] * np.asarray(cool, np.float32)
    out = out + np.clip(v / 30, 0, 1.5)[..., None] * np.asarray(warm, np.float32)
    return out


def finish(rgb, height, mean, sharpen=0.35):
    """Down to 64 px, a gentle sharpen, the average colour set to `mean`."""
    a = down(rgb.astype(np.float32))
    a = a + sharpen * (a - blur3(a))
    if mean is not None:
        a = a + (np.asarray(mean, np.float32) - a.reshape(-1, 3).mean(0))
    h = down(height.astype(np.float32))
    return np.dstack([np.clip(a, 12, 243), np.clip(h, 40, 255)]).round().astype(np.uint8)


def save(name, arr):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(arr, "RGBA").save(os.path.join(OUT, name + ".png"))


def lump(cx, cy, rx, ry, seed, rough=0.18, angle=0.0):
    """An irregular blob: (mask, u, v) with u, v its local coordinates (-1..1)."""
    r = rng(seed)
    dx, dy = wrapd(XX, cx), wrapd(YY, cy)
    ca, sa = np.cos(angle), np.sin(angle)
    u, v = (dx * ca + dy * sa) / rx, (-dx * sa + dy * ca) / ry
    th = np.arctan2(v, u)
    edge = 1.0
    for k in (2, 3, 5):
        edge = edge + rough * r.uniform(0.3, 1.0) * np.cos(k * th + r.uniform(0, 6.28)) / (k - 1)
    d = np.sqrt(u * u + v * v) / edge
    return d, dx / max(rx, ry), dy / max(rx, ry)


def scatter(seed, count, rmin, rmax, edge=EDGE, gap=0.8, tries=4000, taken=()):
    """Centres and radii inside the margin, spread apart."""
    r = rng(seed)
    out = list(taken)
    count += len(out)
    for _ in range(tries):
        if len(out) >= count:
            break
        rad = r.uniform(rmin, rmax)
        lo, hi = edge + rad, S - edge - rad
        cx, cy = r.uniform(lo, hi), r.uniform(lo, hi)
        if all((cx - a) ** 2 + (cy - b) ** 2 > ((rad + c) * gap) ** 2 for a, b, c in out):
            out.append((cx, cy, rad))
    return out


def stroke(points, width):
    """A soft line through points (no wrapping: points stay inside the tile)."""
    im = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    for i in range(len(points) - 1):
        t = i / max(len(points) - 2, 1)
        w = max(1, int(round(width * (1.0 - 0.45 * t))))
        d.line([points[i], points[i + 1]], fill=255, width=w)
    return np.asarray(im, np.float32) / 255


def wander(seed, start, angle, steps, step, bend, edge=EDGE):
    """A random walk that stops before it reaches the margin."""
    r = rng(seed)
    x, y = start
    pts = [(x, y)]
    for _ in range(steps):
        angle += r.uniform(-bend, bend)
        x, y = x + step * np.cos(angle), y + step * np.sin(angle)
        if not (edge + 3 < x < S - edge - 3 and edge + 3 < y < S - edge - 3):
            break
        pts.append((float(x), float(y)))
    return pts


# ---------------------------------------------------------------- dirt, subsoil

DIRT = (95, 68, 46)
SUBSOIL = (117, 90, 61)
# Cool umber in the shadows, warm straw in the light.
EARTH_COOL, EARTH_WARM = (-4, -1, 3), (4, 2, -3)


def earth(seed, mean, kind):
    r = rng(seed)
    sub = kind == "subsoil"
    v = grain(seed + 1, 3.0) + band(seed + 2, 3, 7) * 1.6
    h = 200 + band(seed + 3, 5, 12) * 8
    stone = np.zeros((S, S), np.float32)
    root = np.zeros((S, S), np.float32)
    # Layered clods: broad flat lumps first, then crumbs on and between them.
    clods = scatter(seed + 4, 13 if sub else 15, 20, 34, gap=0.78)
    crumbs = scatter(seed + 5, 34 if sub else 40, 7, 13, gap=0.9)
    for n, (cx, cy, rad) in enumerate(clods + crumbs):
        big = n < len(clods)
        d, _, dy = lump(cx, cy, rad * 1.15, rad * 0.78, seed + 100 + n, 0.22, r.uniform(-0.35, 0.35))
        body = np.clip((1.0 - d) / 0.25, 0, 1)
        tone = r.uniform(-3.5, 4.5) if big else r.uniform(-4, 5)
        rim = np.clip(1.0 - np.abs(d - 0.82) / 0.22, 0, 1)
        v = v * (1 - 0.35 * body) + body * tone
        v += rim * np.clip(-dy * 2.2, 0, 1) * (8.5 if big else 7.0)     # sunlit upper edge
        under = np.clip(1.0 - np.abs(d - 1.06) / 0.24, 0, 1) * np.clip(dy * 2.2, 0, 1)
        v -= under * (13.0 if big else 9.5)                              # shadow crevice below
        dome = np.clip(1.0 - d * d, 0, 1)
        h = np.maximum(h - under * 30, np.where(d < 1, 196 + dome * (56 if big else 46), h))
    # A few stones, small and irregular, none of them bright.
    for n, (cx, cy, rad) in enumerate(scatter(seed + 6, 7 if sub else 4, 6, 12, gap=2.2)):
        d, _, dy = lump(cx, cy, rad, rad * r.uniform(0.6, 0.85), seed + 300 + n, 0.35, r.uniform(0, 3.14))
        body = np.clip((1.0 - d) / 0.15, 0, 1)
        stone = np.maximum(stone, body)
        v = v + body * (np.clip(-dy * 2, -1, 1) * 6 + r.uniform(-2, 4))
        under = np.clip(1.0 - np.abs(d - 1.15) / 0.3, 0, 1) * np.clip(dy * 2.5, 0, 1)
        v -= under * 9
        h = np.where(d < 1, 226 + np.clip(1 - d * d, 0, 1) * 29, h)
    # Root wisps: thin, curving, a little paler.
    for n, (cx, cy, _) in enumerate(scatter(seed + 7, 1 if sub else 3, 30, 40, gap=1.3)):
        a = r.uniform(0.3, 2.8)
        pts = wander(seed + 400 + n, (cx, cy), a, 11, 6.0, 0.6)
        line = stroke(pts, 4.0)
        if len(pts) > 6:
            fork = wander(seed + 420 + n, pts[len(pts) // 2], a + r.choice((-1.1, 1.1)), 6, 5.0, 0.4)
            line = np.maximum(line, stroke(fork, 3.0))
        root = np.maximum(root, line)
    rgb = shade(mean, v, EARTH_COOL, EARTH_WARM)
    rgb = mix(rgb, (126, 113, 93) if sub else (109, 96, 80), stone * 0.62)
    if sub:
        # Clay streaks: flat rusty and pale lenses.
        for n, (cx, cy, rad) in enumerate(scatter(seed + 8, 5, 18, 28, gap=1.3)):
            d, _, _ = lump(cx, cy, rad * 1.5, rad * 0.28, seed + 500 + n, 0.3, r.uniform(-0.15, 0.15))
            rgb = mix(rgb, (134, 92, 58) if n % 2 else (140, 115, 82), np.clip((1.1 - d) / 0.5, 0, 1) * 0.4)
    rgb = mix(rgb, (132, 106, 74), root * (0.45 if sub else 0.55))
    h = np.where(root > 0.5, np.maximum(h, 232), h)
    return finish(rgb, h, mean)


# ---------------------------------------------------------------- granite

GRANITE = (151, 145, 140)
STONE_COOL, STONE_WARM = (-4, -1, 5), (4, 2, -3)


def voronoi(seed, count, warp=0.0, sx=1.0):
    """Wrapping Voronoi cells: (label, distance to the second nearest - nearest,
    seed points)."""
    r = rng(seed)
    pts = []
    side = int(np.ceil(np.sqrt(count)))
    for gy in range(side):
        for gx in range(side):
            pts.append(((gx + r.uniform(0.1, 0.9)) * S / side, (gy + r.uniform(0.1, 0.9)) * S / side))
    x = XX + (band(seed + 1, 4, 9) * warp if warp else 0)
    y = YY + (band(seed + 2, 4, 9) * warp if warp else 0)
    d = np.stack([np.sqrt((wrapd(x, px) / sx) ** 2 + wrapd(y, py) ** 2) for px, py in pts])
    lab = np.argmin(d, 0)
    two = np.partition(d, 1, 0)[:2]
    return lab, two[1] - two[0], pts


def inner_cells(lab, n):
    """1 for cells wholly inside the margin, a small share for those that reach it."""
    border = np.ones((S, S), bool)
    border[EDGE:S - EDGE, EDGE:S - EDGE] = False
    w = np.ones(n, np.float32)
    w[np.unique(lab[border])] = 0.2
    return w


def granite(seed):
    r = rng(seed)
    # Clusters of angular facets: crystals of 6-7 px, grouped by broader patches.
    lab, f, pts = voronoi(seed, 100, warp=3.0)
    weight = inner_cells(lab, len(pts))
    broad = band(seed + 3, 2, 4)
    tone = np.zeros(len(pts), np.float32)
    kind = np.zeros(len(pts), int)
    for i, (px, py) in enumerate(pts):
        b = broad[int(py) % S, int(px) % S]
        u = r.uniform()
        if u < 0.14:
            kind[i] = 1          # pink feldspar
            tone[i] = r.uniform(0, 7)
        elif u < 0.23:
            kind[i] = 2          # dark mica
            tone[i] = r.uniform(-9, -5)
        else:
            tone[i] = r.uniform(-9, 11)
        tone[i] += b * 2
    v = (tone * weight)[lab] + grain(seed + 4, 3.5)
    # Each facet tilts a little: lit on one side, shaded on the other.
    cy = np.array([p[1] for p in pts], np.float32)[lab]
    v += np.clip(-wrapd(YY, cy) / 14, -1, 1) * 5.5 * weight[lab]
    crease = np.clip(1.0 - f / 3.5, 0, 1) * weight[lab]
    v -= crease * 7.5
    rgb = shade(GRANITE, v, STONE_COOL, STONE_WARM)
    rgb = mix(rgb, (164, 140, 128), (kind == 1)[lab] * weight[lab] * 0.4)
    rgb = mix(rgb, (104, 106, 114), (kind == 2)[lab] * weight[lab] * 0.14)
    h = 236 + (tone * weight)[lab] * 0.5 - crease * 16
    # Two short joints in the face.
    for n, (cx, ccy, _) in enumerate(scatter(seed + 5, 2, 40, 50, gap=1.2)):
        pts2 = wander(seed + 600 + n, (cx, ccy), r.uniform(-0.6, 0.6), 9, 8.0, 0.25)
        line = stroke(pts2, 4.0)
        lip = np.roll(line, 4, axis=0) * (1 - line)
        rgb = mix(rgb, (101, 99, 103), line * 0.6)
        rgb = mix(rgb, (174, 168, 160), lip * 0.55)
        h = np.where(line > 0.5, 196, h)
    return finish(rgb, h, GRANITE, sharpen=0.3)


# ---------------------------------------------------------------- gravel

GRAVEL = tuple(int(c) for c in np.asarray(Image.open(os.path.join(SRC, "gravel.png")).convert("RGB")).reshape(-1, 3).mean(0).round())


def gravel(seed):
    """Rounded pebbles of three sizes lying on grit."""
    r = rng(seed)
    v = grain(seed + 1, 10.0) + band(seed + 2, 6, 14) * 4.0 + 2.0
    h = 190 + band(seed + 3, 8, 16) * 8
    rgb = shade(GRAVEL, v, STONE_COOL, STONE_WARM)
    tints = [(132, 126, 115), (142, 126, 108), (116, 117, 118), (150, 141, 122)]
    # large first, then ever smaller ones in the room left, right up to the plain edge
    stones = scatter(seed + 4, 9, 17, 25, edge=10, gap=0.9)
    stones = scatter(seed + 5, 34, 10, 15, edge=9, gap=0.88, taken=stones)
    stones = scatter(seed + 6, 120, 4, 9, edge=8, gap=0.85, tries=20000, taken=stones)
    # smallest first, so the large ones lie on top
    for n, (cx, cy, rad) in enumerate(sorted(stones, key=lambda t: t[2])):
        d, _, dy = lump(cx, cy, rad, rad * r.uniform(0.66, 0.9), seed + 100 + n, 0.2, r.uniform(-0.7, 0.7))
        body = np.clip((1.0 - d) / 0.12 + 0.5, 0, 1)
        dy = np.clip(dy * 1.4, -1, 1)
        under = np.clip(1.0 - np.abs(d - 1.14) / 0.25, 0, 1) * np.clip(dy * 2.5, 0, 1)
        rgb = mix(rgb, np.asarray(GRAVEL) * 0.74 + np.array((0, 1, 4)), under * 0.7)
        face = shade(tints[int(r.integers(len(tints)))], r.uniform(-5, 7) - dy * 13 + grain(seed + 300 + n % 7, 2.5),
                     STONE_COOL, STONE_WARM)
        rgb = rgb * (1 - body[..., None]) + face * body[..., None]
        h = np.where(d < 1, 214 + np.clip(1 - d * d, 0, 1) * 41, h - under * 30)
    return finish(rgb, h, GRAVEL)


# ---------------------------------------------------------------- limestone

LIMESTONE = (177, 174, 151)
LIME_COOL, LIME_WARM = (-5, -2, 5), (4, 3, -3)
CRACK = (124, 122, 116)


def pits(seed, count, v, h, rmin=4, rmax=7):
    for n, (cx, cy, rad) in enumerate(scatter(seed, count, rmin, rmax, gap=2.0)):
        d, _, dy = lump(cx, cy, rad, rad * 0.7, seed + 700 + n, 0.3)
        hole = np.clip((1.0 - d) / 0.3, 0, 1)
        v = v - hole * 16
        v = v + np.clip(1.0 - np.abs(d - 1.2) / 0.35, 0, 1) * np.clip(dy * 2.5, 0, 1) * 8
        h = np.where(d < 1, h - hole * 40, h)
    return v, h


def limestone_top(seed):
    """Clints: broad weathered plates cut by crisp fracture lines."""
    r = rng(seed)
    lab, f, pts = voronoi(seed + 6, 9, warp=4.5)
    weight = inner_cells(lab, len(pts))
    tone = np.array([r.uniform(-7, 8) for _ in pts], np.float32)
    v = band(seed + 3, 2, 6) * 2.5 + grain(seed + 4, 2.4) + (tone * np.maximum(weight, 0.45))[lab]
    h = 240 + band(seed + 5, 3, 8) * 6
    # The fractures run where plates meet, and die out raggedly before the edge.
    plate, gapd, _ = voronoi(seed + 6, 9, warp=4.5)
    inset = np.minimum(np.minimum(XX, S - XX), np.minimum(YY, S - YY))
    window = np.clip((inset - EDGE + band(seed + 8, 3, 7) * 5) / 4.0, 0, 1) * (inset > EDGE)
    strength = np.clip(0.95 + band(seed + 9, 2, 4) * 0.5, 0, 1)
    lines = np.clip((4.6 - gapd) / 1.5, 0, 1) * window * strength
    v, h = pits(seed + 7, 6, v, h)
    rgb = shade(LIMESTONE, v, LIME_COOL, LIME_WARM)
    lip = np.roll(lines, 4, axis=0) * (1 - lines)
    rgb = mix(rgb, CRACK, lines * 0.9)
    rgb = mix(rgb, (199, 196, 172), lip * 0.75)
    h = np.where(lines > 0.4, 140, h)
    return finish(rgb, h, LIMESTONE)


def limestone_side(seed=812):
    """Bedding planes: uneven beds, crisp partings, a few upright joints."""
    r = rng(seed)
    wob = [band(seed + 10 + i, 1, 5) * 2.6 for i in range(5)]
    tops = [8, 62, 108, 182, 222]               # bed boundaries, uneven thickness
    lines = np.zeros((S, S), np.float32)
    lip = np.zeros((S, S), np.float32)
    over = np.zeros((S, S), np.float32)
    bed = np.full((S, S), len(tops) - 1)
    for i, y in enumerate(tops):
        d = YY - (y + wob[i])
        d = (d + S / 2) % S - S / 2
        width = (3.4, 1.6, 2.8, 1.5, 2.6)[i]
        broken = np.clip(0.85 + band(seed + 30 + i, 2, 5) * (0.2 if i % 2 == 0 else 0.6), 0, 1)
        lines = np.maximum(lines, np.clip(width * (0.6 + 0.4 * broken) - np.abs(d) + 0.6, 0, 1) * broken)
        lip = np.maximum(lip, np.clip(1 - np.abs(d - width - 3.5) / 3.0, 0, 1))
        over = np.maximum(over, np.clip(1 - np.abs(d + width + 5) / 6.0, 0, 1))
        nxt = (tops[i + 1] + wob[i + 1]) if i + 1 < len(tops) else None
        if nxt is not None:
            bed = np.where((YY >= y + wob[i]) & (YY < nxt), i, bed)
    tone = np.array([3, -5, 5, -3, 7], np.float32)
    v = tone[bed] + band(seed + 1, 2, 6) * 2.2 + grain(seed + 2, 2.4)
    v += lip * 9 - over * 7
    h = 238 + band(seed + 3, 3, 8) * 6 - over * 12
    # Upright joints, each inside one bed.
    for n, (x, i) in enumerate([(52, 0), (164, 2), (30, 2), (140, 4)]):
        y0 = tops[i] + 3
        y1 = (tops[i + 1] if i + 1 < len(tops) else S + tops[0]) - 4
        y1 = y0 + int((y1 - y0) * (0.95 if n % 2 == 0 else 0.6))
        px = x
        pts = []
        for y in range(y0, y1 + 1, 9):
            px += r.uniform(-4, 4)
            pts.append((px, y))
            px += 1.6 if n % 2 else -1.2
        for off in (0, -S):     # the last bed wraps round to the top
            joint = stroke([(a, b + off) for a, b in pts], 3.4)
            side = np.roll(joint, 4, axis=1) * (1 - joint)
            lines = np.maximum(lines, joint * 0.85)
            v += side * 7
    v, h = pits(seed + 4, 7, v, h)
    rgb = shade(LIMESTONE, v, LIME_COOL, LIME_WARM)
    rgb = mix(rgb, CRACK, lines * 0.82)
    h = np.where(lines > 0.5, 140, h)
    return finish(rgb, h, LIMESTONE)


# ---------------------------------------------------------------- dry stone

# rock: stone colour, courses (heights of 256), stone widths, corner rounding
WALLS = {
    "granite":   {"colour": (154, 148, 142), "courses": (66, 54, 74, 62), "widths": (56, 104), "round": 9},
    "limestone": {"colour": (169, 163, 143), "courses": (58, 72, 52, 74), "widths": (60, 112), "round": 7},
    "sandstone": {"colour": (186, 158, 118), "courses": (70, 60, 66, 60), "widths": (68, 116), "round": 8},
    "shale":     {"colour": (86, 91, 96), "courses": (34, 30, 42, 28, 38, 32, 26, 26), "widths": (70, 140), "round": 4},
    "slate":     {"colour": (88, 94, 106), "courses": (32, 26, 36, 30, 28, 40, 30, 34), "widths": (76, 150), "round": 3},
    "basalt":    {"colour": (76, 76, 79), "courses": (74, 56, 68, 58), "widths": (44, 80), "round": 4},
    "obsidian":  {"colour": (50, 47, 56), "courses": (60, 70, 58, 68), "widths": (50, 92), "round": 3},
}
MORTAR = {"": None, "clay_": (137, 102, 74), "moss_": (86, 96, 58)}


def wall_layout(seed, spec):
    """Which stone each pixel belongs to and its distance to that stone's top,
    bottom and sides."""
    r = rng(seed)
    heights = np.array(spec["courses"], float)
    ys = np.concatenate([[0], np.cumsum(heights)])[:-1] + 7
    wob = [band(seed + 20 + i, 2, 7) * 3.0 for i in range(len(ys))]
    stone = np.zeros((S, S), int)
    top = np.zeros((S, S), np.float32)
    bot = np.zeros((S, S), np.float32)
    side = np.zeros((S, S), np.float32)
    count = 0
    lean = band(seed + 40, 2, 6) * 2.6
    for i, y in enumerate(ys):
        nxt = ys[i + 1] + wob[i + 1] if i + 1 < len(ys) else ys[0] + S + wob[0]
        y0 = y + wob[i]
        h = (YY - y0) % S
        height = nxt - y0
        inside = h < height
        widths = []
        total = 0
        while total < S - spec["widths"][0]:
            w = r.uniform(*spec["widths"])
            widths.append(w)
            total += w
        widths = np.array(widths) * S / total
        start = r.uniform(0, S) if i % 2 == 0 else r.uniform(0, S)
        x0 = start
        for k, w in enumerate(widths):
            tilt = r.uniform(-0.16, 0.16)
            off = (XX - x0 - lean - (h - height / 2) * tilt) % S
            here = inside & (off < w)
            stone[here] = count
            side[here] = np.minimum(off, w - off)[here]
            top[here] = h[here]
            bot[here] = (height - h)[here]
            x0 += w
            count += 1
            # some stones are two thinner ones laid on each other
            if height.mean() > 54 and r.random() < 0.2:
                cut = r.uniform(0.38, 0.62)
                low = here & (h > height * cut)
                stone[low] = count
                top[low] = (h - height * cut)[low]
                bot[here & ~low] = (height * cut - h)[here & ~low]
                count += 1
    return stone, top, bot, side, count


def stone_face(rock, seed, v, stone, count):
    """Each rock's own shapes, drawn inside its stones."""
    r = rng(seed)
    extra = np.zeros((S, S), np.float32)
    if rock == "granite":
        lab, f, pts = voronoi(seed + 1, 150, warp=2.5)
        t = np.array([r.uniform(-7, 8) if r.random() > 0.12 else -15 for _ in pts], np.float32)
        v = v + t[lab] * 0.8
    elif rock == "limestone":
        v = v + band(seed + 1, 4, 10) * 2.0
        v, extra = pits(seed + 2, 16, v, extra)
    elif rock == "sandstone":
        wob = band(seed + 1, 1, 4) * 3.0
        v = v + np.sin((YY + wob) * 2 * np.pi * 17 / S) * 4.0 + band(seed + 2, 14, 24) * 1.6
    elif rock in ("shale", "slate"):
        wob = band(seed + 1, 1, 4) * 2.0
        lines = np.clip(np.sin((YY + wob) * 2 * np.pi * 23 / S) * 3 - 2.0, 0, 1)
        v = v - lines * 6.0 + np.roll(lines, 4, 0) * 3.0
    elif rock in ("basalt", "obsidian"):
        lab, f, pts = voronoi(seed + 1, 60, warp=2.0, sx=1.0 if rock == "basalt" else 0.6)
        glassy = rock == "obsidian"
        t = np.array([r.uniform(-8, 8) for _ in pts], np.float32)
        v = v + t[lab] * (1.0 if glassy else 0.8)
        edge = np.clip(1.0 - f / 4.0, 0, 1)
        v = v + edge * (12.0 if glassy else -5.0)
        if glassy:       # one curved gleam across some stones
            gleam = np.clip(np.sin((XX * 0.6 + YY) * 2 * np.pi * 5 / S + band(seed + 3, 2, 4) * 1.2) * 4 - 3.2, 0, 1)
            v = v + gleam * 9.0
    return v


def wall(rock, packing, seed):
    spec = WALLS[rock]
    r = rng(seed)
    stone, top, bot, side, count = wall_layout(seed, spec)
    packed = MORTAR[packing]
    gap = 4.6 if packed is not None else 3.6      # half the joint, 1 to 2 px at 64
    jag = band(seed + 2, 8, 18) * 1.5
    rad = spec["round"] * 2.0
    near_y = np.minimum(top, bot)
    # rounded corners: the distance to the stone's outline
    cx, cy = np.clip(rad - side, 0, None), np.clip(rad - near_y, 0, None)
    dist = np.where((cx > 0) & (cy > 0), rad - np.sqrt(cx ** 2 + cy ** 2), np.minimum(side, near_y))
    dist = dist + jag - gap
    face = np.clip(dist / 2.0 + 0.5, 0, 1)
    span = 0.55 if rock in ("basalt", "obsidian") else 1.0
    tone = np.array([r.uniform(-12, 11) for _ in range(count)], np.float32) * span
    hue = np.array([r.uniform(-1, 1) for _ in range(count)], np.float32)
    v = tone[stone] + grain(seed + 3, 3.0) + band(seed + 4, 4, 9) * 2.6
    v = stone_face(rock, seed + 50, v, stone, count)
    # sunlit upper edge, shaded lower edge, softened sides
    bevel = np.clip(1.0 - dist / 10.0, 0, 1)
    upper = bevel * ((top < side + 6) & (top < bot))
    lower = bevel * ((bot < side + 6) & (bot <= top))
    dark = rock in ("basalt", "obsidian", "shale", "slate")
    v += upper * (15 if dark else 19) - lower * (12 if dark else 20) - bevel * (1 - upper) * (1 - lower) * 5
    col = np.asarray(spec["colour"], np.float32)
    rgb = shade(col, v, STONE_COOL, STONE_WARM)
    rgb = rgb + (hue[stone][..., None] * np.array((3.0, 0.0, -3.0), np.float32))
    # The crevice: recessed and warm grey, never black.
    crev = col * (0.66 if dark else 0.52) + np.array((8, 3, -1), np.float32)
    joint = np.zeros((S, S, 3), np.float32) + crev
    joint = joint + (band(seed + 5, 10, 22) * 3.0)[..., None]
    h_face = 214 + np.clip(dist / 16.0, 0, 1) * 41 + (tone[stone] * 0.4)
    h_joint = np.full((S, S), 80.0, np.float32)
    if packing == "clay_":
        joint = shade(packed, band(seed + 6, 5, 12) * 6.0 + grain(seed + 7, 5.0), EARTH_COOL, EARTH_WARM)
        joint = mix(joint, crev, np.clip(1 + (dist + 2) / 3.0, 0, 1) * (dist < 0) * 0.45)
        h_joint[:] = 165
    elif packing == "moss_":
        clumps = band(seed + 6, 12, 26)
        joint = shade(packed, clumps * 9.0 + grain(seed + 7, 4.0), (-6, 0, 6), (8, 5, -6))
        joint = mix(joint, crev, np.clip(-clumps - 0.4, 0, 1))
        h_joint = 160 + np.clip(clumps, -1, 2) * 22
        # moss creeping up over the ledges
        creep = np.clip((band(seed + 8, 4, 9) - 0.5) * 2, 0, 1) * np.clip(1 - dist / 14.0, 0, 1)
        face = face * (1 - creep * (top < bot + 8) * 0.9)
    rgb = joint * (1 - face[..., None]) + rgb * face[..., None]
    h = h_joint * (1 - face) + h_face * face
    return finish(rgb, h, None, sharpen=0.3)


# ---------------------------------------------------------------- earth sides

def sides(dirt):
    """The blocks that are dirt under a fringe keep their fringe and take the new dirt."""
    wave = band(900, 3, 8)
    w64 = down(wave)[0]          # one row is enough for a ragged lower edge

    def under(name, depth, green):
        old = np.asarray(Image.open(os.path.join(SRC, name + ".png")).convert("RGBA"), np.float32)
        yy, xx = np.mgrid[0:64, 0:64]
        edge = depth + w64[xx] * 1.6
        if green:        # leaves and blades: a hard outline, some hanging further down
            g, r_ = old[..., 1], old[..., 0]
            share = ((yy < np.round(edge)) | ((g > r_ * 1.02) & (yy < 30))).astype(np.float32)
        else:            # litter and trodden caps fade into the dirt
            share = np.clip((edge + 2.0 - yy) / 4.0, 0, 1).astype(np.float32)
        new = dirt.astype(np.float32).copy()
        new[..., :3] = new[..., :3] * (1 - share[..., None]) + old[..., :3] * share[..., None]
        new[..., 3] = np.maximum(new[..., 3], 255 * share)
        if green:        # a soft shadow under the fringe
            keep = share > 0.5
            below = np.roll(keep & ~np.roll(keep, -1, 0), 1, 0) & ~keep
            new[..., :3][below] *= np.array((0.86, 0.87, 0.91), np.float32)
        save(name, new.round().astype(np.uint8))

    under("grass_side", 8, True)
    under("forest_floor_side", 5, False)
    under("heath_side", 15, True)
    for n in ("1", "2"):
        under("trail_earth_side_" + n, 14, False)
        under("packed_earth_side_" + n, 14, False)


# ---------------------------------------------------------------- readability

def check(path, names):
    """Each face tiled 4x4 as seen at 1 m, 10 m and 40 m (1280x720, 75 degrees:
    a metre is about 470, 47 and 12 px), turned at random where the shader may."""
    r = rng(5)
    turnable = ("dirt", "subsoil", "granite", "gravel", "limestone_top")
    rows = []
    for name in names:
        im = Image.open(os.path.join(OUT, name + ".png")).convert("RGB")
        t = Image.new("RGB", (256, 256))
        for a in range(4):
            for b in range(4):
                tile = im
                if name.startswith(turnable):
                    tile = im.rotate(90 * int(r.integers(4)))
                    if r.integers(2):
                        tile = tile.transpose(Image.FLIP_LEFT_RIGHT)
                t.paste(tile, (a * 64, b * 64))
        row = Image.new("RGB", (512 + 12 + 188 + 12 + 48, 512 + 24), (38, 36, 34))
        ImageDraw.Draw(row).text((4, 6), name + "   close (1 m), 10 m, 40 m", fill=(235, 232, 225))
        row.paste(t.resize((512, 512), Image.NEAREST).crop((0, 0, 512, 512)), (0, 24))
        row.paste(t.resize((188, 188), Image.BOX), (524, 24))
        row.paste(t.resize((48, 48), Image.BOX), (724, 24))
        rows.append(row)
    cols = 3
    w, h = rows[0].size
    sheet = Image.new("RGB", (cols * (w + 10), ((len(rows) + cols - 1) // cols) * (h + 10)), (20, 20, 20))
    for i, row in enumerate(rows):
        sheet.paste(row, ((i % cols) * (w + 10), (i // cols) * (h + 10)))
    sheet.save(path)


def main():
    dirt1 = earth(1201, DIRT, "dirt")
    save("dirt_1", dirt1)
    save("dirt_2", earth(3407, DIRT, "dirt"))
    save("subsoil_1", earth(5519, SUBSOIL, "subsoil"))
    save("subsoil_2", earth(7723, SUBSOIL, "subsoil"))
    save("granite_1", granite(231))
    save("granite_2", granite(877))
    save("gravel", gravel(641))
    save("limestone_top", limestone_top(411))
    save("limestone_top_2", limestone_top(1733))
    save("limestone_side", limestone_side())
    seeds = {"granite": 11, "limestone": 23, "sandstone": 37, "shale": 41, "slate": 53, "basalt": 67, "obsidian": 79}
    for rock, s in seeds.items():
        for packing in MORTAR:
            save("dry_stone_" + packing + rock, wall(rock, packing, s))
    sides(dirt1)
    if CHECK:
        check(CHECK, ["dirt_1", "dirt_2", "subsoil_1", "subsoil_2", "granite_1", "granite_2", "gravel", "limestone_top",
                      "limestone_top_2", "limestone_side", "dry_stone_granite", "dry_stone_clay_limestone",
                      "dry_stone_moss_sandstone", "dry_stone_slate", "dry_stone_basalt", "dry_stone_obsidian"])


main()
