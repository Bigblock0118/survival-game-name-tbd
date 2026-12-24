"""Voxel models for the meadow puffballs and parasols (Block, question 2029:
"puffballs and parasols on the meadow").

Drawn in the same fine block-built style as the mushroom models Block
approved in Codex's pull request 630 (cells of 6 mm, caps cut in vertical
columns with radial colour, every cell face-joined to the ground), so the
ten kinds look like one set:
  puffball  pear-shaped cream balls on a short wrinkled foot, the head
            studded with small pale warts; stand 1 a cluster of small
            common puffballs, stand 2 one big smooth meadow puffball with
            two young ones beside it
  parasol   tall, slim stem banded like a snake's skin in brown, a bulb at
            its foot, a thick ring high on the stem, and a broad flat cap
            of brown scales on buff round a dark brown knob; young ones are
            closed "drumsticks"; stand 1 one open cap and a drumstick,
            stand 2 two open caps and a drumstick

`SPECIES` plugs into plants_voxel.build() (as moor_models and
stump_shoots_models do). `body(kind, scale, seed, young)` is one fruiting
body alone, which tools/items/meadow_mushrooms_art.py lays on its side for
the picked item.
"""
import math
import random
from collections import deque

from plants_voxel import Grid

V = 0.006   # cell size (m), as in pull request 630's mushrooms


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def tint(c, d):
    return tuple(max(0, min(255, round(x + d))) for x in c)


def circle(r, x0=0.0, z0=0.0):
    for x in range(math.floor(x0 - r), math.ceil(x0 + r) + 1):
        for z in range(math.floor(z0 - r), math.ceil(z0 + r) + 1):
            d = math.hypot(x - x0, z - z0)
            if d <= r + 0.14:
                yield x, z, d


# --- puffball ------------------------------------------------------------------------

PUFF_TOP = (244, 239, 224)
PUFF_SIDE = (226, 217, 194)
PUFF_FOOT = (205, 190, 158)
PUFF_WART = (250, 247, 236)
PUFF_WART_DARK = (196, 182, 150)


def puffball_body(g, ox, oz, scale, rng, smooth=False):
    """A pear-shaped puffball: a round head on a short tapering foot."""
    R = max(2.6, 0.024 * scale / V)
    head_y = R * (1.05 if smooth else 1.25)
    top = head_y + R * (0.9 if smooth else 0.95)
    cols = {}
    for y in range(int(math.ceil(top)) + 1):
        if y <= head_y:
            # the foot widens into the head (a smooth one sits low, nearly round)
            t = y / max(head_y, 1.0)
            r = R * ((0.62 if smooth else 0.42) + (0.98 - (0.62 if smooth else 0.42)) * math.sin(t * math.pi / 2) ** 1.4)
        else:
            q = (y - head_y) / (top - head_y)
            r = R * math.sqrt(max(0.0, 1.0 - q * q)) * (1.0 - 0.05 * q)
        if r < 0.5:
            continue
        for x, z, d in circle(r, ox, oz):
            hgt = y / top
            col = mix(PUFF_FOOT, PUFF_SIDE, min(1.0, hgt / 0.45))
            if hgt > 0.6:
                col = mix(col, PUFF_TOP, (hgt - 0.6) / 0.4)
            if not smooth and y < head_y * 0.7 and (x * 3 + z * 5 + y * 2) % 7 == 0:
                col = mix(col, PUFF_FOOT, 0.6)   # the wrinkled foot
            g.c[(x, y, z)] = tint(col, rng.choice([-4, -2, 0, 2, 4]))
            cols[(x, z)] = max(cols.get((x, z), -1), y)
    # warts on the upper half of the head: one raised cell each, spaced out
    if not smooth:
        spots = [k for k in cols if cols[k] > head_y * 0.9]
        rng.shuffle(spots)
        chosen = []
        for (x, z) in spots:
            if any((x - a) ** 2 + (z - b) ** 2 < 2.5 for a, b in chosen):
                continue
            chosen.append((x, z))
            y = cols[(x, z)]
            g.c[(x, y + 1, z)] = PUFF_WART if rng.random() < 0.75 else PUFF_WART_DARK
            if len(chosen) > len(spots) * 0.22:
                break
    return g


def puffball(stage, var):
    rng = random.Random(4100 + var)
    g = Grid(V, 4100 + var)
    if var == 1:
        layout = [((0, 0), 1.0), ((7, 3), 0.78), ((-5, 6), 0.7), ((2, -7), 0.62), ((-8, -3), 0.55)]
        for (x, z), s in layout:
            puffball_body(g, x, z, s, rng)
    else:
        puffball_body(g, 0, 0, 1.75, rng, smooth=True)
        puffball_body(g, 11, 4, 0.6, rng)
        puffball_body(g, -6, 10, 0.5, rng)
    return grounded(g)


# --- parasol -------------------------------------------------------------------------

PAR_STEM = (226, 212, 184)
PAR_BAND = (138, 100, 66)
PAR_BULB = (214, 198, 166)
PAR_RING = (240, 232, 214)
PAR_RING_EDGE = (160, 124, 86)
PAR_CAP = (226, 208, 172)
PAR_SCALE = (134, 94, 58)
PAR_SCALE_DARK = (104, 70, 42)
PAR_KNOB = (96, 64, 38)
PAR_GILL = (242, 237, 222)


def parasol_body(g, ox, oz, scale, rng, young=False):
    """One parasol: a tall banded stem, a bulb, a ring and a flat scaly cap
    (young: a closed brown drumstick)."""
    h = max(12, round((0.15 if young else 0.21) * scale / V))
    sr = max(1.0, 0.0065 * scale / V)
    lean = rng.choice([(1, 0), (-1, 0), (0, 1), (0, -1), (0, 0)])
    phase = rng.uniform(0.0, math.tau)
    for y in range(h + 1):
        t = y / h
        cx = ox + round(lean[0] * t)
        cz = oz + round(lean[1] * t)
        r = sr * (1.0 + 1.1 * max(0.0, 1.0 - t * 7.0))   # the bulb at the foot
        for x, z, d in circle(max(0.8, r), cx, cz):
            if t < 0.13:
                col = PAR_BULB
            else:
                a = math.atan2(z - cz, x - cx)
                band = math.sin(y * 0.9 + 2.0 * math.sin(a * 2 + phase)) > 0.35
                col = mix(PAR_STEM, PAR_BAND, 0.75) if band and t < 0.82 else PAR_STEM
            g.c[(x, y, z)] = tint(col, rng.choice([-5, -2, 0, 2, 5]))
    tx = ox + lean[0]
    tz = oz + lean[1]
    if young:
        # the closed cap: an egg on the stem's top, brown with paler cracks
        R = max(3.0, 0.03 * scale / V)
        hh = R * 1.7
        for j in range(int(hh) + 1):
            q = j / hh
            r = R * math.sin(math.pi * (0.15 + 0.85 * q)) ** 0.7
            for x, z, d in circle(max(0.7, r), tx, tz):
                crack = (x * 5 + z * 3 + j * 2) % 6 == 0 and q < 0.8
                col = mix(PAR_SCALE, PAR_KNOB, q ** 2)
                if crack:
                    col = PAR_CAP
                g.c[(x, h - 2 + j, z)] = tint(col, rng.choice([-4, 0, 4]))
        return
    # the ring: a thick collar high on the stem, pale with a brown edge
    ry = round(h * 0.74)
    for x, z, d in circle(sr + 2.8, tx, tz):
        if d >= sr - 0.2:
            g.c[(x, ry, z)] = PAR_RING_EDGE if d > sr + 2.0 else PAR_RING
            if d < sr + 2.0:
                g.c[(x, ry + 1, z)] = PAR_RING
    # the cap: broad and nearly flat, a low dome with a dark knob in the
    # middle; brown scales in rings, thickest toward the middle
    R = max(6.0, 0.085 * scale / V)
    for x, z, d in circle(R * 1.05, tx, tz):
        a = math.atan2(z - tz, x - tx)
        rad = R * (1.0 + 0.04 * math.sin(6 * a + phase))
        q = d / rad
        if q > 1.0:
            continue
        bottom = h + round(max(0.0, q - 0.75) * -2.5)   # the rim turns down a little
        top = h + 1 + round(2.2 * max(0.0, 1.0 - q * q) ** 0.5)
        if q < 0.16:
            top += 2   # the knob
        for y in range(bottom, top + 1):
            if y == bottom:
                col = tint(PAR_GILL, -10 if (round(a * 24 / math.tau) % 2) else 0)
            elif q < 0.16:
                col = PAR_KNOB
            else:
                col = PAR_CAP
                ring = (q * 9.0 + 0.35 * math.sin(a * 5 + phase)) % 1.0
                shred = math.sin(a * (10 + round(q * 18)) + phase * 3 + q * 7)
                if (ring < 0.42 and shred > -0.1) or (q < 0.32 and shred > -0.6):
                    col = PAR_SCALE if shred < 0.7 else PAR_SCALE_DARK
                col = tint(col, rng.choice([-5, -2, 0, 2, 5]))
            g.c[(x, y, z)] = col


def parasol(stage, var):
    rng = random.Random(4200 + var)
    g = Grid(V, 4200 + var)
    if var == 1:
        parasol_body(g, 0, 0, 1.0, rng)
        parasol_body(g, 19, 9, 0.85, rng, young=True)
    else:
        parasol_body(g, 0, 0, 1.0, rng)
        parasol_body(g, -24, 14, 0.8, rng)
        parasol_body(g, 6, 22, 0.75, rng, young=True)
    return grounded(g)


def grounded(g):
    """Keep only cells face-joined to a cell on the ground (no floating bits)."""
    keep = {k for k in g.c if k[1] == 0}
    todo = deque(keep)
    while todo:
        k = todo.popleft()
        for axis in range(3):
            for s in (-1, 1):
                p = list(k)
                p[axis] += s
                p = tuple(p)
                if p in g.c and p not in keep:
                    keep.add(p)
                    todo.append(p)
    for k in set(g.c) - keep:
        del g.c[k]
    return g


def body(kind, scale=1.0, seed=1, young=False):
    """One fruiting body alone (for the picked item)."""
    rng = random.Random(seed)
    g = Grid(V, seed)
    if kind == "puffball":
        puffball_body(g, 0, 0, scale, rng)
    else:
        parasol_body(g, 0, 0, scale, rng, young)
    return grounded(g)


SPECIES = {
    "puffball": (puffball, ["fruiting"]),
    "parasol": (parasol, ["fruiting"]),
}
