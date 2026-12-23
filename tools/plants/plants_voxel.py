"""Voxel models for the wild plants, so each species reads as itself in the
world (Block, 2026-12-20: "Plants need distinct clear visuals to make them
identifiable"). Until now most wild plants were crossed painted sprites
that read as more grass at a few metres; the cereals and sphagnum already
had voxel models.

Each species is built from its real look, kept to one strong silhouette and
one key colour that still reads at 20-30 m:
  nettle         dark green column of opposite, toothed leaves; green tassels
  ramps          two or three broad bright leaves on wine-red stalks; white ball
  dandelion      flat jagged rosette; bright yellow heads; white clocks
  plantain       flat rosette of broad ribbed leaves; brown rat-tail spikes
  yarrow         feathery grey-green fronds; flat white flower plates
  mullein        big silver-grey woolly rosette; one tall yellow spike
  rushes         dense dark blue-green round spikes; brown tufts on the side
  reeds          tall straw-green canes with leaves held out flat; purple plumes
  cattail        tall flat blue-green leaves; dark brown "sausage" heads
  hazel_coppice  grey-brown stems from a stool, round leaves; yellow catkins
  willow         straight slender orange-olive wands, narrow silvery leaves
  raspberry      upright arching canes, toothed three-leaflet leaves; white flowers; bright red berries
  blackberry     sprawling purple-red thorny arches, dark leaves; pink-white flowers; red then black berries
  elderberry     tall grey-barked shrub, big compound leaves; flat cream flower plates; drooping purple-black clusters
  wild_flax      a sheaf of wiry blue-green stems with tiny narrow leaves; sky-blue flowers; round tan seed bolls; straw-gold when dead
  milkweed       stout upright stems, big broad grey-green leaves in pairs; dusky pink flower balls; warty pods; split pods and white silk when dead
  heather        low dark cushion of wiry shoots; mauve-purple all over in late summer; bronze in winter
  bilberry       knee-high bright green angled twigs, small fresh leaves; pink bells; blue-black berries
  gorse          head-high dense mound of dark green spines, brown inside; bright yellow flowers
  bracken        curled spring shoots; stalks bending over into one broad triangular frond; rust-orange when dead
  cotton_grass   tussock of narrow dark leaves with red-brown tips; white cotton tufts on stalks
  cranberry      thread stems creeping flat on the moss, tiny dark leaves; pink flowers; big red berries kept into winter
  bog_myrtle     waist-high bush of straight red-brown twigs, grey-green leaves; orange catkins on bare twigs in spring
  bogbean        three broad leaflets on thick stalks out of the water; a spike of frilly white stars, pink in bud
  sedge          fountain of sharp yellow-green leaves on a dark stool with a straw skirt; dark brown spikes
  bog_pine_snag  thin leaning silver-grey dead pine, snapped top, a few broken branch stubs

Writes assets/models/voxel_plants.json in the voxelized.json format
(key -> {"v": cell size m, "o": origin m, "c": [[x, y, z, r, g, b], ...]}),
keys plant.<species>_<stage>_<n> (n = 1, 2: two looks per stage), which
VoxelItems merges with its other cell models; data/textures.json "models"
names them per stage. The model's base is at y = 0 on the block top, centred.

Run from the repository root: python3 tools/plants/plants_voxel.py [species,...]
"""
import json
import math
import os
import random
import sys

OUT = "assets/models/voxel_plants.json"


class Grid:
    """Cells of size v (metres), coloured (r, g, b)."""

    def __init__(self, v, seed):
        self.v = v
        self.c = {}
        self.r = random.Random(seed)

    def i(self, x):
        return int(math.floor(x / self.v + 1e-6))

    def put(self, x, y, z, col, keep=False):
        k = (self.i(x), max(0, self.i(y)), self.i(z))
        if keep and k in self.c:
            return
        self.c[k] = col

    def pick(self, cols):
        return self.r.choice(cols) if isinstance(cols, list) else cols

    def line(self, p0, p1, cols, w=0, keep=False):
        """A one-cell (w = 0) or w-metre-square line from p0 to p1."""
        n = max(1, int(math.dist(p0, p1) / (self.v * 0.4)))
        for s in range(n + 1):
            t = s / n
            x, y, z = (p0[q] + (p1[q] - p0[q]) * t for q in range(3))
            col = cols(t) if callable(cols) else self.pick(cols)
            if w <= 0:
                self.put(x, y, z, col, keep)
                continue
            h = w / 2
            for a in range(self.i(x - h + 1e-4), self.i(x + h - 1e-4) + 1):
                for k in range(self.i(z - h + 1e-4), self.i(z + h - 1e-4) + 1):
                    self.c.setdefault((a, self.i(y), k), col) if keep else self.c.__setitem__((a, self.i(y), k), col)

    def curve(self, p0, d, length, bend, cols, w=0, keep=False):
        """A stem from p0 along unit d, curving downward by `bend` (m of drop
        at the tip, rising quadratically). Returns the tip point."""
        n = 8
        pts = []
        for s in range(n + 1):
            t = s / n
            pts.append((p0[0] + d[0] * length * t, p0[1] + d[1] * length * t - bend * t * t, p0[2] + d[2] * length * t))
        for a, b in zip(pts, pts[1:]):
            self.line(a, b, cols, w, keep)
        return pts[-1]

    def blade(self, p0, d, length, width, bend, cols, shape="lance", tooth=0, rib=None, flat=False):
        """A flat leaf from p0 along unit d (curving down by bend at the tip),
        `width` metres at its widest; its face is held across the horizontal
        side direction. shape: lance (widest a third along), oval (widest in
        the middle), strap (even, tapering at the tip). tooth > 0 notches its
        edge every `tooth` cells (toothed or jagged leaves). rib: a midrib
        colour. flat: lying (its face up) rather than held on edge."""
        side = (-d[2], 0.0, d[0])
        sl = math.hypot(side[0], side[2])
        side = (side[0] / sl, 0.0, side[2] / sl) if sl > 1e-6 else (1.0, 0.0, 0.0)
        n = max(2, int(length / (self.v * 0.45)))
        for s in range(n + 1):
            t = s / n
            if shape == "oval":
                wt = math.sin(math.pi * min(1.0, t * 1.02)) ** 0.7
            elif shape == "strap":
                wt = 1.0 if t < 0.75 else max(0.0, (1.0 - t) / 0.25)
            elif shape == "heart":
                wt = math.sin(math.pi * (0.15 + 0.85 * t)) ** 0.8
            else:
                wt = (t / 0.33) ** 0.6 if t < 0.33 else max(0.0, (1.0 - t) / 0.67) ** 0.9
            half = width * 0.5 * wt
            if tooth and (s // tooth) % 2 == 1:
                half *= 0.6
            cx = p0[0] + d[0] * length * t
            cy = p0[1] + d[1] * length * t - bend * t * t
            cz = p0[2] + d[2] * length * t
            m = max(0, int(half / (self.v * 0.5)))
            for u in range(-m, m + 1):
                off = u * self.v * 0.5
                col = rib if (rib is not None and u == 0) else self.pick(cols)
                if flat:
                    self.put(cx + side[0] * off, cy, cz + side[2] * off, col)
                else:
                    # held on edge, tilted: the face rises a little to the side
                    self.put(cx + side[0] * off, cy + abs(off) * 0.25, cz + side[2] * off, col)

    def disc(self, c, r, cols, dome=0.0):
        """A flat round plate (dome lifts its middle)."""
        m = int(r / self.v) + 1
        for a in range(-m, m + 1):
            for b in range(-m, m + 1):
                dd = math.hypot(a, b) * self.v
                if dd <= r:
                    self.put(c[0] + a * self.v, c[1] + dome * (1 - (dd / r) ** 2), c[2] + b * self.v, self.pick(cols))

    def ball(self, c, r, cols, squash=1.0):
        m = int(r / self.v) + 1
        for a in range(-m, m + 1):
            for b in range(-m, m + 1):
                for k in range(-m, m + 1):
                    if math.hypot(a, b / squash, k) * self.v <= r:
                        self.put(c[0] + a * self.v, c[1] + b * self.v, c[2] + k * self.v, self.pick(cols))

    def entry(self):
        xs = [k[0] for k in self.c]; ys = [k[1] for k in self.c]; zs = [k[2] for k in self.c]
        mx, my, mz = min(xs), min(ys), min(zs)
        nx, nz = max(xs) - mx + 1, max(zs) - mz + 1
        # keep the plant's root at the model's centre: offset from the cell grid's own origin
        cells = sorted([k[0] - mx, k[1] - my, k[2] - mz] + list(col) for k, col in self.c.items())
        o = [round(mx * self.v, 4), 0.0, round(mz * self.v, 4)]
        return {"v": self.v, "o": o, "c": cells}


def dirv(yaw, pitch):
    """Unit vector at compass angle yaw, pitch up from level (radians)."""
    return (math.cos(yaw) * math.cos(pitch), math.sin(pitch), math.sin(yaw) * math.cos(pitch))


def ring(g, n, jitter=0.5):
    a0 = g.r.uniform(0, math.tau)
    return [a0 + k * math.tau / n + g.r.uniform(-jitter, jitter) / n * math.tau * 0.3 for k in range(n)]


# --- species --------------------------------------------------------------------

NETTLE_LEAF = [(72, 122, 58), (84, 136, 66), (64, 112, 52)]
NETTLE_STEM = [(98, 128, 66), (88, 118, 60)]
NETTLE_TASSEL = [(170, 180, 112), (156, 168, 100)]
NETTLE_DEAD = [(112, 86, 56), (98, 76, 50), (128, 100, 66)]


def nettle(stage, var):
    g = Grid(0.02, 100 + var)
    grow = {"young": 0.45, "mature": 0.95, "flowering": 1.0, "dormant": 0.95}[stage]
    stems = 3 if stage == "young" else 5
    for k, a in enumerate(ring(g, stems)):
        r0 = g.r.uniform(0.03, 0.09)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = 0.6 * grow * g.r.uniform(0.75, 1.05)
        lean = dirv(a, math.radians(84))
        top = (base[0] + lean[0] * h, h, base[2] + lean[2] * h)
        dead = stage == "dormant"
        g.line(base, top, NETTLE_DEAD if dead else NETTLE_STEM)
        # opposite leaf pairs, each pair turned a quarter from the last
        pairs = max(2, int(h / 0.07))
        for p in range(pairs):
            t = 0.25 + 0.72 * p / max(1, pairs - 1)
            node = (base[0] + (top[0] - base[0]) * t, h * t, base[2] + (top[2] - base[2]) * t)
            size = 0.11 * (1.15 - 0.5 * t) * (0.7 if stage == "young" else 1.0)
            for s in (0, math.pi):
                ya = a + p * math.pi / 2 + s
                if dead and g.r.random() < 0.6:
                    continue
                g.blade(node, dirv(ya, math.radians(-15)), size, size * 0.6, size * 0.35,
                        NETTLE_DEAD if dead else NETTLE_LEAF, shape="heart", tooth=1)
                if stage == "flowering" and 0.35 < t < 0.85:
                    tip = (node[0] + math.cos(ya) * 0.03, node[1], node[2] + math.sin(ya) * 0.03)
                    g.curve(tip, dirv(ya, math.radians(-50)), 0.07, 0.02, NETTLE_TASSEL)
        # pointed tip
        g.blade(top, dirv(a, math.radians(70)), 0.05, 0.03, 0.0, NETTLE_DEAD if dead else NETTLE_LEAF)
    return g


RAMPS_LEAF = [(104, 160, 70), (96, 150, 64), (114, 170, 78)]
RAMPS_STALK = [(150, 58, 82), (136, 50, 74)]
RAMPS_WILT = [(176, 160, 96), (160, 146, 84)]
RAMPS_FLOWER = [(238, 236, 226), (226, 224, 212)]
RAMPS_SCAPE = [(120, 150, 80)]


def ramps(stage, var):
    g = Grid(0.015, 200 + var)
    plants = 3 if stage == "young" else 5
    for a in ring(g, plants):
        r0 = g.r.uniform(0.02, 0.08)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        if stage == "flowering":
            # leaves gone by flowering: withered leaves flat on the ground, a bare stalk with a white ball
            if g.r.random() < 0.7:
                g.blade((base[0], 0.005, base[2]), dirv(a + 0.5, 0.0), 0.16, 0.05, 0.0, RAMPS_WILT, shape="oval", flat=True)
            top = (base[0], g.r.uniform(0.24, 0.32), base[2])
            g.line(base, top, RAMPS_SCAPE)
            g.ball(top, 0.025, RAMPS_FLOWER)
            continue
        size = 0.17 if stage == "mature" else 0.09
        for leaf in range(2):
            ya = a + leaf * math.pi + g.r.uniform(-0.4, 0.4)
            stalk = (base[0] + math.cos(ya) * 0.01, size * 0.22, base[2] + math.sin(ya) * 0.01)
            g.line(base, stalk, RAMPS_STALK)
            g.blade(stalk, dirv(ya, math.radians(62)), size, size * 0.42, size * 0.35, RAMPS_LEAF, shape="oval", rib=(84, 132, 56))
    return g


DAND_LEAF = [(98, 156, 54), (110, 168, 60), (90, 146, 48)]
DAND_STALK = [(150, 170, 104)]
DAND_BUD = [(96, 140, 56)]
DAND_FLOWER = [(246, 200, 36), (240, 186, 28)]
DAND_CLOCK = [(238, 238, 232), (226, 226, 220)]


def dandelion(stage, var):
    g = Grid(0.015, 300 + var)
    leaves = 7 if stage == "young" else 10
    size = 0.09 if stage == "young" else 0.15
    for a in ring(g, leaves):
        g.blade((0, 0.01, 0), dirv(a, math.radians(14)), size * g.r.uniform(0.8, 1.1), size * 0.32, 0.01,
                DAND_LEAF, shape="lance", tooth=1, flat=True)
    if stage == "young":
        return g
    heads = 3 if stage == "mature" else 4
    for a in ring(g, heads):
        h = g.r.uniform(0.2, 0.34) if stage != "seeding" else g.r.uniform(0.3, 0.42)
        r1 = g.r.uniform(0.05, 0.1)
        top = (math.cos(a) * r1, h, math.sin(a) * r1)
        g.line((math.cos(a) * 0.015, 0.01, math.sin(a) * 0.015), top, DAND_STALK)
        if stage == "mature":
            g.ball(top, 0.012, DAND_BUD)
        elif stage == "flowering":
            g.disc(top, 0.03, DAND_FLOWER, dome=0.012)
            g.disc((top[0], top[1] - 0.015, top[2]), 0.018, DAND_BUD)
        else:
            g.ball(top, 0.035, DAND_CLOCK)
    return g


PLANT_LEAF = [(82, 134, 60), (92, 146, 66), (74, 124, 54)]
PLANT_RIB = (128, 164, 96)
PLANT_SPIKE_G = [(96, 120, 64), (88, 112, 58)]
PLANT_SPIKE = [(104, 82, 58), (92, 72, 52)]
PLANT_ANTHER = [(222, 212, 168), (210, 200, 158)]


def plantain(stage, var):
    g = Grid(0.015, 400 + var)
    leaves = 5 if stage == "young" else 8
    size = 0.08 if stage == "young" else 0.13
    for a in ring(g, leaves):
        g.blade((0, 0.01, 0), dirv(a, math.radians(20)), size * g.r.uniform(0.85, 1.1), size * 0.62, 0.015,
                PLANT_LEAF, shape="oval", rib=PLANT_RIB, flat=True)
    if stage == "young":
        return g
    spikes = 3 if stage == "mature" else 5
    for a in ring(g, spikes):
        h = g.r.uniform(0.2, 0.3)
        r1 = g.r.uniform(0.04, 0.08)
        top = (math.cos(a) * r1, h, math.sin(a) * r1)
        g.line((math.cos(a) * 0.015, 0.01, math.sin(a) * 0.015), top, PLANT_SPIKE_G)
        sl = 0.07
        start = (top[0], top[1] - sl, top[2])
        g.line(start, top, PLANT_SPIKE if stage == "flowering" else PLANT_SPIKE_G, w=0.03 if stage == "flowering" else 0)
        if stage == "flowering":
            mid = (top[0], top[1] - sl * 0.45, top[2])
            g.disc(mid, 0.022, PLANT_ANTHER)
    return g


YAR_LEAF = [(116, 146, 84), (128, 158, 92), (106, 136, 76)]
YAR_STEM = [(112, 132, 80)]
YAR_FLOWER = [(234, 230, 216), (224, 220, 206), (240, 236, 224)]
YAR_FLOWER_PINK = [(232, 200, 208), (222, 188, 198), (238, 214, 220)]


def yarrow(stage, var):
    g = Grid(0.015, 500 + var)
    fronds = 7 if stage == "young" else 11
    size = 0.09 if stage == "young" else 0.16
    for a in ring(g, fronds):
        # a feathery frond: a midrib with short side combs
        d = dirv(a, math.radians(40))
        tip = g.curve((0, 0.01, 0), d, size, size * 0.3, YAR_LEAF)
        n = int(size / 0.015)
        for s in range(1, n):
            t = s / n
            p = (d[0] * size * t, 0.01 + d[1] * size * t - size * 0.3 * t * t, d[2] * size * t)
            for sgn in (-1, 1):
                side = (-d[2] * sgn, 0, d[0] * sgn)
                if (s + (sgn > 0)) % 2 == 0:
                    g.put(p[0] + side[0] * 0.016, p[1] + 0.006, p[2] + side[2] * 0.016, g.pick(YAR_LEAF))
    if stage != "flowering":
        return g
    heads = 3
    cols = YAR_FLOWER_PINK if var == 2 else YAR_FLOWER
    for a in ring(g, heads):
        h = g.r.uniform(0.38, 0.52)
        r1 = g.r.uniform(0.07, 0.11)
        top = (math.cos(a) * r1, h, math.sin(a) * r1)
        g.line((0, 0.01, 0), top, YAR_STEM)
        for k in range(3):
            ya = a + k * 2.1
            g.blade((top[0] * (0.3 + 0.2 * k), h * (0.3 + 0.18 * k), top[2] * (0.3 + 0.2 * k)), dirv(ya, math.radians(30)), 0.06, 0.02, 0.01, YAR_LEAF, tooth=1)
        g.disc((top[0], top[1] + 0.005, top[2]), 0.05, cols, dome=0.015)
    return g


MULL_LEAF = [(150, 168, 128), (162, 178, 140), (140, 158, 120)]
MULL_RIB = (176, 190, 156)
MULL_SPIKE = [(140, 156, 116), (130, 148, 108)]
MULL_FLOWER = [(238, 204, 56), (230, 192, 48)]
MULL_SEED = [(104, 76, 48), (92, 66, 42), (116, 86, 54)]


def mullein(stage, var):
    g = Grid(0.025, 600 + var)
    leaves = 6 if stage == "young" else 9
    size = 0.16 if stage == "young" else 0.3
    if stage == "seeding":
        size = 0.18
    for a in ring(g, leaves):
        g.blade((0, 0.02, 0), dirv(a, math.radians(42)), size * g.r.uniform(0.85, 1.05), size * 0.55, size * 0.3,
                MULL_SEED if stage == "seeding" and g.r.random() < 0.5 else MULL_LEAF, shape="oval", rib=MULL_RIB)
    if stage in ("young", "mature"):
        if stage == "mature":   # second-year heart of the rosette, standing up
            for a in ring(g, 4):
                g.blade((0, 0.03, 0), dirv(a, math.radians(65)), 0.12, 0.06, 0.02, MULL_LEAF, shape="oval")
        return g
    h = 1.5 * g.r.uniform(0.9, 1.05)
    lean = g.r.uniform(-0.04, 0.04)
    top = (lean, h, lean * 0.5)
    g.line((0, 0.02, 0), top, MULL_SPIKE if stage == "flowering" else MULL_SEED, w=0.05)
    # clasping leaves up the stem, getting smaller
    for k in range(5):
        t = 0.08 + 0.09 * k
        p = (top[0] * t, h * t, top[2] * t)
        g.blade(p, dirv(k * 2.4, math.radians(35)), 0.16 * (1 - t), 0.07 * (1 - t), 0.02,
                MULL_LEAF if stage == "flowering" else MULL_SEED, shape="oval")
    # the flowering spike: the top half dotted thick with yellow
    for s in range(int(h * 0.5 / g.v)):
        y = h * 0.5 + s * g.v
        t = y / h
        for a in range(4):
            if g.r.random() < (0.75 if stage == "flowering" else 0.6):
                ya = a * math.pi / 2 + g.r.uniform(-0.3, 0.3)
                cols = MULL_FLOWER if stage == "flowering" and g.r.random() < 0.8 else MULL_SEED
                g.put(top[0] * t + math.cos(ya) * 0.045, y, top[2] * t + math.sin(ya) * 0.045, g.pick(cols))
    return g


RUSH_STEM = [(84, 146, 98), (96, 160, 108), (76, 134, 90)]
RUSH_TIP = [(118, 160, 100), (128, 168, 108)]
RUSH_FLOWER = [(130, 96, 56), (118, 86, 50), (144, 108, 62)]
RUSH_DEAD = [(122, 110, 70), (140, 124, 80)]


def rushes(stage, var):
    g = Grid(0.02, 700 + var)
    n = 14 if stage == "young" else 26
    hmax = 0.9 * (0.45 if stage == "young" else 1.0)
    for k in range(n):
        a = g.r.uniform(0, math.tau)
        r0 = g.r.uniform(0.0, 0.08)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = hmax * g.r.uniform(0.6, 1.0)
        d = dirv(a, math.radians(g.r.uniform(72, 86)))
        dead = stage == "dormant" and g.r.random() < 0.5
        top = g.curve(base, d, h, h * 0.06, lambda t, dd=dead: g.pick(RUSH_DEAD if dd else (RUSH_TIP if t > 0.96 else RUSH_STEM)))
        if stage in ("flowering", "dormant") and g.r.random() < 0.45:
            t = 0.68
            p = (base[0] + (top[0] - base[0]) * t, base[1] + (top[1] - base[1]) * t, base[2] + (top[2] - base[2]) * t)
            ya = a + g.r.choice([-1, 1]) * 1.3
            for s in range(4):
                g.put(p[0] + math.cos(ya) * 0.02 * (1 + s % 2), p[1] - s * 0.012, p[2] + math.sin(ya) * 0.02 * (1 + s // 2), g.pick(RUSH_FLOWER))
    return g


REED_CANE = [(126, 146, 80), (138, 156, 88)]
REED_LEAF = [(122, 156, 92), (132, 166, 100), (112, 146, 84)]
REED_PLUME = [(112, 78, 92), (128, 92, 104), (100, 70, 84)]
REED_DRY = [(206, 186, 136), (194, 174, 124), (214, 196, 148)]
REED_DRY_PLUME = [(214, 204, 184), (200, 190, 170)]


def reeds(stage, var):
    g = Grid(0.035, 800 + var)
    n = 6 if stage == "young" else 9
    hmax = 1.8 * (0.5 if stage == "young" else 1.0)
    dry = stage == "dormant"
    for k in range(n):
        a = g.r.uniform(0, math.tau)
        r0 = g.r.uniform(0.0, 0.18)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = hmax * g.r.uniform(0.75, 1.0)
        d = dirv(a, math.radians(g.r.uniform(80, 88)))
        top = g.curve(base, d, h, 0.03, REED_DRY if dry else REED_CANE)
        # broad leaves held out level from the cane, alternate sides
        leaves = int(h / 0.22)
        for s in range(leaves):
            t = 0.18 + 0.75 * s / max(1, leaves)
            p = (base[0] + (top[0] - base[0]) * t, h * t, base[2] + (top[2] - base[2]) * t)
            ya = a + (s % 2) * math.pi + g.r.uniform(-0.5, 0.5)
            if dry and g.r.random() < 0.5:
                continue
            g.blade(p, dirv(ya, math.radians(18)), 0.3, 0.07, 0.1, REED_DRY if dry else REED_LEAF, shape="lance")
        if stage in ("flowering", "dormant"):
            # a dense plume, drooping to one side
            plume = REED_DRY_PLUME if dry else REED_PLUME
            pa = a + 0.6
            for s in range(7):
                t = s / 6
                g.ball((top[0] + math.cos(pa) * 0.06 * t * t, top[1] + 0.03 - 0.07 * t * t + 0.035 * s * (1 - t), top[2] + math.sin(pa) * 0.06 * t * t),
                       0.045 * (1 - 0.4 * t), plume)
    return g


CAT_LEAF = [(114, 152, 100), (124, 162, 108), (104, 142, 92)]
CAT_DRY = [(176, 150, 98), (160, 136, 88), (188, 162, 108)]
CAT_STALK = [(110, 132, 80)]
CAT_HEAD = [(138, 88, 52), (126, 80, 46), (150, 98, 58)]
CAT_SPIKE = [(150, 130, 80)]
CAT_FLUFF = [(226, 218, 198), (214, 206, 186)]


def cattail(stage, var):
    g = Grid(0.04, 900 + var)
    grow = {"shoot": 0.28, "young": 0.45, "mature": 0.65, "flowering": 0.95, "dormant": 0.95}[stage]
    h = 2.4 * grow
    dry = stage == "dormant"
    for k in range(11 if grow > 0.5 else 6):
        a = g.r.uniform(0, math.tau)
        r0 = g.r.uniform(0.0, 0.16)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        ln = h * g.r.uniform(0.7, 1.0)
        # long flat straps, bending over near the tip
        g.blade(base, dirv(a, math.radians(g.r.uniform(78, 86))), ln, 0.08, ln * g.r.uniform(0.08, 0.25),
                CAT_DRY if dry else CAT_LEAF, shape="strap")
    if stage in ("flowering", "dormant"):
        for k in range(2 + var):
            a = g.r.uniform(0, math.tau)
            base = (math.cos(a) * 0.05, 0.0, math.sin(a) * 0.05)
            sh = h * g.r.uniform(0.85, 1.0)
            top = (base[0], sh, base[2])
            g.line(base, top, CAT_DRY if dry else CAT_STALK)
            g.line((top[0], sh - 0.28, top[2]), (top[0], sh - 0.02, top[2]), CAT_FLUFF if dry else CAT_HEAD, w=0.09)
            g.line((top[0], sh, top[2]), (top[0], sh + 0.14, top[2]), CAT_SPIKE)
            if dry:
                g.ball((top[0] + 0.04, sh - 0.14, top[2]), 0.07, CAT_FLUFF)
    return g


HAZ_STEM = [(150, 120, 92), (162, 132, 102), (140, 112, 86)]
HAZ_LEAF = [(102, 152, 60), (114, 164, 68), (94, 142, 54)]
HAZ_CUT = [(214, 184, 134)]
HAZ_CATKIN = [(222, 196, 86), (210, 182, 74)]


def hazel_coppice(stage, var):
    g = Grid(0.04, 1000 + var)
    grow = {"cut": 0.25, "young": 0.55, "mature": 1.0, "dormant": 1.0}[stage]
    # the stool: a low knot of old wood
    g.ball((0, 0.04, 0), 0.14, HAZ_STEM, squash=0.4)
    if stage == "cut":
        for a in ring(g, 6):
            p = (math.cos(a) * 0.1, 0.0, math.sin(a) * 0.1)
            g.line(p, (p[0], 0.12, p[2]), HAZ_STEM, w=0.06)
            g.put(p[0], 0.13, p[2], HAZ_CUT[0])
    n = 4 if stage == "cut" else 9
    h = 2.2 * grow
    for a in ring(g, n):
        r0 = g.r.uniform(0.04, 0.12)
        base = (math.cos(a) * r0, 0.04, math.sin(a) * r0)
        d = dirv(a, math.radians(g.r.uniform(70, 80)))
        sh = h * g.r.uniform(0.75, 1.0)
        top = g.curve(base, d, sh, sh * 0.12, HAZ_STEM)
        if stage == "dormant":
            for s in range(3):
                t = 0.55 + 0.15 * s
                p = (base[0] + (top[0] - base[0]) * t, base[1] + (top[1] - base[1]) * t, base[2] + (top[2] - base[2]) * t)
                g.line((p[0] + 0.04, p[1], p[2]), (p[0] + 0.04, p[1] - 0.12, p[2]), HAZ_CATKIN)
            continue
        # round leaves, alternate along the top two-thirds, held flat
        leaves = max(2, int(sh / 0.13))
        for s in range(leaves):
            t = 0.35 + 0.65 * s / leaves
            p = (base[0] + (top[0] - base[0]) * t, base[1] + (top[1] - base[1]) * t, base[2] + (top[2] - base[2]) * t)
            ya = a + (s % 2 - 0.5) * 2.2 + g.r.uniform(-0.4, 0.4)
            g.disc((p[0] + math.cos(ya) * 0.1, p[1] - 0.02, p[2] + math.sin(ya) * 0.1), 0.085 if stage != "cut" else 0.06, HAZ_LEAF)
    return g


WIL_WAND = [(150, 140, 74), (138, 128, 66), (160, 150, 82)]
WIL_WAND_WINTER = [(196, 104, 50), (182, 92, 44), (206, 116, 58)]
WIL_LEAF = [(136, 164, 112), (150, 176, 126), (124, 152, 102)]
WIL_CUT = [(220, 206, 160)]


def willow(stage, var):
    g = Grid(0.035, 1100 + var)
    grow = {"cut": 0.25, "young": 0.55, "mature": 1.0, "dormant": 1.0}[stage]
    g.ball((0, 0.035, 0), 0.12, [(110, 92, 70), (98, 82, 62)], squash=0.4)
    if stage == "cut":
        for a in ring(g, 5):
            p = (math.cos(a) * 0.09, 0.0, math.sin(a) * 0.09)
            g.line(p, (p[0], 0.1, p[2]), [(110, 92, 70)], w=0.05)
            g.put(p[0], 0.11, p[2], WIL_CUT[0])
    n = 5 if stage == "cut" else 14
    h = 2.0 * grow
    wand = WIL_WAND_WINTER if stage == "dormant" else WIL_WAND
    for a in ring(g, n):
        r0 = g.r.uniform(0.02, 0.1)
        base = (math.cos(a) * r0, 0.03, math.sin(a) * r0)
        # long, straight, unbranched wands fanning out like a vase
        d = dirv(a, math.radians(g.r.uniform(66, 80)))
        sh = h * g.r.uniform(0.7, 1.0)
        top = (base[0] + d[0] * sh, base[1] + d[1] * sh, base[2] + d[2] * sh)
        g.line(base, top, wand)
        if stage == "dormant":
            continue
        leaves = int(sh / 0.07)
        for s in range(leaves):
            t = 0.3 + 0.7 * s / leaves
            p = (base[0] + (top[0] - base[0]) * t, base[1] + (top[1] - base[1]) * t, base[2] + (top[2] - base[2]) * t)
            ya = a + (1 if s % 2 else -1) * g.r.uniform(0.9, 1.5)
            # narrow lance leaves angled up along the wand
            g.line(p, (p[0] + math.cos(ya) * 0.08, p[1] + 0.05, p[2] + math.sin(ya) * 0.08), WIL_LEAF)
    return g

# --- berry bushes (Block, 2026-12-21: "Add berry bushes") ------------------------

RASP_CANE = [(128, 98, 70), (118, 90, 64), (138, 108, 78)]
RASP_CANE_OLD = [(112, 98, 84), (102, 90, 78), (122, 108, 92)]
RASP_LEAF = [(86, 140, 62), (96, 152, 70), (76, 128, 56)]
RASP_LEAF_UNDER = [(150, 176, 128)]
RASP_FLOWER = [(246, 240, 226), (236, 230, 212)]
RASP_BERRY = [(196, 34, 60), (178, 28, 54), (212, 52, 74)]
RASP_BERRY_GREEN = [(150, 170, 90)]


def _on_cane(base, d, length, bend, t):
    """The point t (0-1) along a stem made by Grid.curve(base, d, length, bend)."""
    return (base[0] + d[0] * length * t, base[1] + d[1] * length * t - bend * t * t, base[2] + d[2] * length * t)


def _leaf3(g, p, yaw, size, cols, tooth=2, under=None):
    """A compound leaf of three leaflets (raspberry, blackberry) held out from p."""
    for k, off in enumerate((-0.55, 0.0, 0.55)):
        a = yaw + off
        d = (math.cos(a), 0.12, math.sin(a))
        ln = size * (1.0 if k == 1 else 0.8)
        g.blade(p, d, ln, ln * 0.7, ln * 0.18, cols, shape="oval", tooth=tooth, flat=True)


def _cluster(g, c, n, cols, r=0.05):
    """A hanging cluster of berries: n drupelet cells packed round c."""
    g.put(c[0], c[1], c[2], g.pick(cols))
    for _ in range(n - 1):
        a = g.r.uniform(0, math.tau)
        rr = g.r.uniform(0.0, r)
        g.put(c[0] + math.cos(a) * rr, c[1] - g.r.uniform(0.0, r * 1.2), c[2] + math.sin(a) * rr, g.pick(cols))


def raspberry(stage, var):
    g = Grid(0.04, 1200 + var)
    grow = {"young": 0.3, "mature": 1.0, "flowering": 1.0, "fruiting": 1.0, "dormant": 1.0}[stage]
    n = 3 if stage == "young" else 7
    h = 1.4 * grow
    cane = RASP_CANE_OLD if stage == "dormant" else RASP_CANE
    for a in ring(g, n):
        r0 = g.r.uniform(0.02, 0.16)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        d = dirv(a, math.radians(g.r.uniform(72, 84)))
        sh = h * g.r.uniform(0.7, 1.0)
        g.curve(base, d, sh, sh * 0.22, cane)
        if stage == "dormant":
            continue
        leaves = max(2, int(sh / 0.2))
        for s in range(leaves):
            p = _on_cane(base, d, sh, sh * 0.22, 0.25 + 0.75 * s / leaves)
            ya = a + (1 if s % 2 else -1) * g.r.uniform(1.0, 1.7)
            _leaf3(g, p, ya, 0.2 if stage != "young" else 0.13, RASP_LEAF)
            if stage == "flowering" and s % 2 == 0:
                q = (p[0] + math.cos(ya) * 0.1, p[1] + 0.03, p[2] + math.sin(ya) * 0.1)
                g.put(q[0], q[1], q[2], g.pick(RASP_FLOWER))
                g.put(q[0] + 0.04, q[1], q[2], g.pick(RASP_FLOWER))
            if stage == "fruiting" and s >= 1:
                q = (p[0] + math.cos(ya) * 0.12, p[1] - 0.04, p[2] + math.sin(ya) * 0.12)
                _cluster(g, q, 4 if s % 2 else 3, RASP_BERRY if (s + var) % 4 else RASP_BERRY_GREEN, 0.06)
    return g


BLACK_CANE = [(112, 62, 70), (100, 54, 62), (124, 72, 80)]
BLACK_CANE_OLD = [(96, 76, 78), (86, 68, 70), (108, 86, 88)]
BLACK_LEAF = [(60, 112, 54), (68, 124, 60), (52, 100, 48)]
BLACK_FLOWER = [(250, 236, 238), (240, 214, 224)]
BLACK_BERRY = [(40, 24, 54), (30, 18, 44), (74, 52, 98)]
BLACK_BERRY_RED = [(176, 40, 64)]


def blackberry(stage, var):
    g = Grid(0.04, 1300 + var)
    grow = {"young": 0.3, "mature": 1.0, "flowering": 1.0, "fruiting": 1.0, "dormant": 1.0}[stage]
    n = 3 if stage == "young" else 9
    cane = BLACK_CANE_OLD if stage == "dormant" else BLACK_CANE
    for a in ring(g, n):
        r0 = g.r.uniform(0.02, 0.1)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        # long arching canes: up first, then over and down to the ground
        d = dirv(a, math.radians(g.r.uniform(48, 62)))
        sh = 1.5 * grow * g.r.uniform(0.75, 1.0)
        g.curve(base, d, sh, sh * 0.5, cane, w=0.0 if stage == "young" else 0.04)
        # thorns: single pale cells along the arch
        thorns = int(sh / 0.3)
        for s in range(thorns):
            p = _on_cane(base, d, sh, sh * 0.5, 0.15 + 0.85 * s / max(1, thorns))
            g.put(p[0], p[1] + 0.04, p[2], (132, 100, 100), keep=True)
        if stage == "dormant":
            continue
        leaves = max(2, int(sh / 0.13))
        for s in range(leaves):
            bx, by, bz = _on_cane(base, d, sh, sh * 0.5, 0.2 + 0.8 * s / leaves)
            ya = a + (1 if s % 2 else -1) * g.r.uniform(1.0, 1.7)
            _leaf3(g, (bx, by, bz), ya, 0.2 if stage != "young" else 0.13, BLACK_LEAF)
            if stage == "flowering" and s % 2 == 0:
                q = (bx + math.cos(ya) * 0.1, by + 0.03, bz + math.sin(ya) * 0.1)
                g.put(q[0], q[1], q[2], g.pick(BLACK_FLOWER))
                g.put(q[0], q[1], q[2] + 0.04, g.pick(BLACK_FLOWER))
            if stage == "fruiting" and s >= 1:
                q = (bx + math.cos(ya) * 0.1, by - 0.05, bz + math.sin(ya) * 0.1)
                _cluster(g, q, 6 if s % 2 else 5, BLACK_BERRY if (s + var) % 4 else BLACK_BERRY_RED, 0.07)
    return g


ELDER_BARK = [(124, 116, 104), (112, 104, 92), (136, 128, 114)]
ELDER_LEAF = [(70, 118, 62), (80, 130, 70), (62, 108, 56)]
ELDER_FLOWER = [(246, 238, 210), (238, 228, 196), (252, 246, 224)]
ELDER_BERRY = [(52, 26, 62), (44, 20, 54), (62, 34, 74)]
ELDER_STEM = [(126, 70, 82)]


def elderberry(stage, var):
    g = Grid(0.05, 1400 + var)
    grow = {"young": 0.3, "mature": 1.0, "flowering": 1.0, "fruiting": 1.0, "dormant": 1.0}[stage]
    n = 3 if stage == "young" else 6
    h = 2.5 * grow
    for a in ring(g, n):
        r0 = g.r.uniform(0.03, 0.14)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        d = dirv(a, math.radians(g.r.uniform(68, 80)))
        sh = h * g.r.uniform(0.75, 1.0)
        g.curve(base, d, sh, sh * 0.2, ELDER_BARK, w=0.0 if stage == "young" else 0.05)
        if stage == "dormant":
            continue
        pairs = max(2, int(sh / 0.3))
        for s in range(pairs):
            p = _on_cane(base, d, sh, sh * 0.2, 0.3 + 0.7 * s / pairs)
            for side in (-1, 1):
                ya = a + side * g.r.uniform(1.2, 1.7)
                # a big compound leaf: a long axis with leaflets down it
                axis = (math.cos(ya), 0.18, math.sin(ya))
                ln = 0.3 if stage != "young" else 0.18
                g.blade(p, axis, ln, ln * 0.55, ln * 0.2, ELDER_LEAF, shape="lance", tooth=2, flat=True)
        if stage in ("flowering", "fruiting"):
            heads = 3 if stage == "flowering" else 4
            for s in range(heads):
                p = _on_cane(base, d, sh, sh * 0.2, 0.75 + 0.25 * s / heads)
                ya = a + g.r.uniform(-1.4, 1.4)
                q = (p[0] + math.cos(ya) * 0.16, p[1] + (0.02 if stage == "flowering" else -0.06), p[2] + math.sin(ya) * 0.16)
                if stage == "flowering":
                    g.disc(q, 0.13, ELDER_FLOWER, dome=0.04)
                else:
                    # a flat head of berries on red-purple stalks, drooping at the edge
                    g.line(p, (q[0], q[1] + 0.08, q[2]), ELDER_STEM)
                    for _ in range(22):
                        b = g.r.uniform(0, math.tau)
                        rr = g.r.uniform(0.0, 0.14)
                        g.put(q[0] + math.cos(b) * rr, q[1] + 0.06 - rr * 0.5, q[2] + math.sin(b) * rr, g.pick(ELDER_BERRY))
    return g


FLAX_STEM = [(104, 140, 98), (96, 132, 92), (112, 148, 104)]
FLAX_LEAF = [(92, 136, 110), (100, 146, 118)]
FLAX_FLOWER = [(112, 156, 232), (96, 140, 222), (130, 172, 240)]
FLAX_BOLL = [(178, 160, 96), (166, 148, 86), (190, 172, 108)]
FLAX_DEAD = [(196, 170, 104), (180, 154, 92), (206, 182, 118)]


def wild_flax(stage, var):
    g = Grid(0.015, 1100 + var)
    grow = {"young": 0.4, "mature": 0.95, "flowering": 1.0, "seeding": 1.0, "dormant": 0.95}[stage]
    dead = stage == "dormant"
    stems = 5 if stage == "young" else 9
    for a in ring(g, stems, 1.0):
        r0 = g.r.uniform(0.0, 0.05)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = 0.6 * grow * g.r.uniform(0.8, 1.05)
        lean = dirv(a, math.radians(g.r.uniform(78, 86)))
        top = (base[0] + lean[0] * h, h, base[2] + lean[2] * h)
        g.line(base, top, FLAX_DEAD if dead else FLAX_STEM)
        # tiny narrow leaves all the way up
        for k in range(int(h / 0.05)):
            t = 0.1 + 0.85 * k / max(1, int(h / 0.05))
            node = (base[0] + (top[0] - base[0]) * t, h * t, base[2] + (top[2] - base[2]) * t)
            if not dead or g.r.random() < 0.3:
                g.line(node, (node[0] + math.cos(a + k * 2.1) * 0.025, node[1] + 0.02, node[2] + math.sin(a + k * 2.1) * 0.025),
                       FLAX_DEAD if dead else FLAX_LEAF)
        if stage == "young" or stage == "mature":
            continue
        # a loose spray at the top: two or three short branches, each with a flower or a boll
        for b in range(g.r.randint(2, 3)):
            ya = a + b * 2.2 + g.r.uniform(-0.4, 0.4)
            tip = (top[0] + math.cos(ya) * 0.04, top[1] + g.r.uniform(0.01, 0.04), top[2] + math.sin(ya) * 0.04)
            g.line(top, tip, FLAX_DEAD if dead else FLAX_STEM)
            if stage == "flowering":
                for dx, dz in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                    g.put(tip[0] + dx * g.v, tip[1] + g.v, tip[2] + dz * g.v, g.pick(FLAX_FLOWER))
            else:
                g.ball((tip[0], tip[1] + g.v, tip[2]), 0.012, FLAX_DEAD if dead else FLAX_BOLL)
    return g


MILK_STEM = [(112, 140, 96), (104, 132, 90)]
MILK_LEAF = [(118, 150, 112), (108, 140, 104), (126, 158, 120)]
MILK_RIB = (196, 200, 170)
MILK_FLOWER = [(196, 120, 150), (184, 108, 140), (208, 134, 160)]
MILK_POD = [(112, 146, 92), (104, 136, 86), (122, 154, 100)]
MILK_DEAD = [(134, 116, 90), (120, 104, 80), (148, 128, 100)]
MILK_SILK = [(244, 242, 236), (232, 230, 222)]


def milkweed(stage, var):
    g = Grid(0.02, 1200 + var)
    grow = {"young": 0.4, "mature": 0.95, "flowering": 1.0, "seeding": 1.0, "dormant": 0.95}[stage]
    dead = stage == "dormant"
    stems = 2 if stage == "young" else 3
    for a in ring(g, stems):
        r0 = g.r.uniform(0.04, 0.1)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = 1.2 * grow * g.r.uniform(0.85, 1.05)
        lean = dirv(a, math.radians(87))
        top = (base[0] + lean[0] * h, h, base[2] + lean[2] * h)
        g.line(base, top, MILK_DEAD if dead else MILK_STEM, w=0.02)
        pairs = max(2, int(h / 0.16))
        for p in range(pairs):
            t = 0.2 + 0.75 * p / max(1, pairs - 1)
            node = (base[0] + (top[0] - base[0]) * t, h * t, base[2] + (top[2] - base[2]) * t)
            for side in (0, math.pi):
                ya = a + p * math.pi / 2 + side
                if dead:
                    if g.r.random() < 0.15:
                        g.blade(node, dirv(ya, math.radians(-40)), 0.1, 0.04, 0.06, MILK_DEAD, shape="oval")
                    continue
                size = 0.17 * (1.1 - 0.4 * t)
                g.blade(node, dirv(ya, math.radians(20)), size, size * 0.55, size * 0.25, MILK_LEAF, shape="oval", rib=MILK_RIB)
            if stage == "flowering" and t > 0.55:
                ya = a + p * math.pi / 2 + math.pi / 2
                g.ball((node[0] + math.cos(ya) * 0.07, node[1] + 0.02, node[2] + math.sin(ya) * 0.07), 0.045, MILK_FLOWER)
            if stage in ("seeding", "dormant") and t > 0.5 and p % 2 == 0:
                ya = a + p * math.pi / 2 + math.pi / 2
                pb = (node[0] + math.cos(ya) * 0.05, node[1], node[2] + math.sin(ya) * 0.05)
                tip = (pb[0] + math.cos(ya) * 0.03, pb[1] + 0.12, pb[2] + math.sin(ya) * 0.03)
                g.line(pb, tip, MILK_DEAD if dead else MILK_POD, w=0.04)
                if dead:   # split open, its silk spilling out
                    for k in range(5):
                        g.put(tip[0] + g.r.uniform(-0.04, 0.04), tip[1] + g.r.uniform(-0.03, 0.05), tip[2] + g.r.uniform(-0.04, 0.04), g.pick(MILK_SILK))
        if stage == "flowering":
            g.ball((top[0], top[1] + 0.03, top[2]), 0.05, MILK_FLOWER)
    return g


# --- granite moor (Block's biome plan, question 2513: all five plants) ---------

HEATH_WOOD = [(96, 74, 58), (84, 64, 50), (108, 84, 66)]
HEATH_LEAF = [(64, 88, 54), (74, 100, 60), (56, 78, 48), (82, 104, 62)]
HEATH_FLOWER = [(156, 98, 150), (140, 84, 138), (174, 118, 164), (162, 104, 140)]
HEATH_BUD = [(128, 96, 122), (112, 92, 96)]
HEATH_WINTER = [(86, 72, 52), (74, 64, 48), (66, 72, 50), (96, 80, 58)]
HEATH_SPENT = [(132, 116, 102), (116, 102, 90), (146, 130, 114)]


def _twig(g, base, d, length, bend, wood, leaf, tips, tip_from, bare=0.28, fill=2):
    """A wiry shoot: woody at the foot, then clothed in tiny leaves (cells set
    beside it), its end in `tips` from tip_from (0-1) on."""
    n = max(2, int(length / (g.v * 0.7)))
    for s in range(n + 1):
        t = s / n
        p = _on_cane(base, d, length, bend, t)
        if t < bare:
            g.put(p[0], p[1], p[2], g.pick(wood), keep=True)
            continue
        cols = tips if (tips is not None and t >= tip_from and g.r.random() < 0.8) else leaf
        g.put(p[0], p[1], p[2], g.pick(cols))
        for _ in range(fill):
            g.put(p[0] + g.r.choice((-1, 0, 1)) * g.v, p[1] + g.r.choice((0, 0, 1)) * g.v, p[2] + g.r.choice((-1, 0, 1)) * g.v,
                  g.pick(cols), keep=True)
    return _on_cane(base, d, length, bend, 1.0)


def heather(stage, var):
    """Ling: a low dark cushion of wiry upright shoots, mauve-purple all over in
    late summer, bronze with grey spent flowers through winter."""
    g = Grid(0.03, 2000 + var)
    grow = {"young": 0.4, "mature": 1.0, "flowering": 1.0, "dormant": 1.0}[stage]
    n = 7 if stage == "young" else 19
    h = 0.46 * grow
    leaf = HEATH_WINTER if stage == "dormant" else HEATH_LEAF
    tips = {"flowering": HEATH_FLOWER, "dormant": HEATH_SPENT, "mature": HEATH_BUD}.get(stage)
    tip_from = {"flowering": 0.42, "dormant": 0.72, "mature": 0.9}.get(stage, 1.0)
    for k, a in enumerate(ring(g, n)):
        inner = k % 3 == 0
        r0 = g.r.uniform(0.0, 0.05)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        pitch = math.radians(g.r.uniform(74, 88) if inner else g.r.uniform(38, 66))
        ln = h * g.r.uniform(0.8, 1.05) * (1.0 if inner else 1.12)
        d = dirv(a, pitch)
        _twig(g, base, d, ln, ln * 0.12, HEATH_WOOD, leaf, tips, tip_from)
        if stage == "young":
            continue
        for t in (0.4, 0.62):
            p = _on_cane(base, d, ln, ln * 0.12, t)
            ya = a + g.r.choice((-1, 1)) * g.r.uniform(0.6, 1.3)
            _twig(g, p, dirv(ya, math.radians(g.r.uniform(50, 75))), ln * 0.45, 0.0, HEATH_WOOD, leaf, tips, tip_from * 0.8, bare=0.0)
    return g


BIL_STEM = [(104, 156, 62), (92, 142, 54), (116, 166, 70)]
BIL_LEAF = [(108, 172, 68), (122, 184, 78), (96, 158, 60)]
BIL_AUTUMN = [(186, 66, 48), (204, 92, 52), (168, 52, 44)]
BIL_FLOWER = [(232, 156, 166), (218, 136, 152)]
BIL_BERRY = [(50, 56, 104), (40, 44, 88), (92, 100, 150)]


def bilberry(stage, var):
    """Bilberry: a knee-high thicket of bright green angled twigs (green all
    winter), small fresh leaves, pink bells, then blue-black berries with a
    pale bloom; a few red leaves hang on after the rest fall."""
    g = Grid(0.025, 2100 + var)
    grow = {"young": 0.45, "mature": 1.0, "flowering": 1.0, "fruiting": 1.0, "dormant": 1.0}[stage]
    n = 5 if stage == "young" else 12
    for a in ring(g, n):
        r0 = g.r.uniform(0.0, 0.07)
        p = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        ya = a
        segs = 2 if stage == "young" else 4
        seg = 0.32 * grow / segs * g.r.uniform(0.85, 1.15) * 1.25
        pitch = math.radians(g.r.uniform(58, 80))
        for s in range(segs):
            d = dirv(ya, pitch)
            q = (p[0] + d[0] * seg, p[1] + d[1] * seg, p[2] + d[2] * seg)
            g.line(p, q, BIL_STEM)
            for leafn in range(2):
                t = 0.4 + 0.5 * leafn
                m = (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t)
                la = ya + (1 if (s + leafn) % 2 else -1) * g.r.uniform(1.1, 1.9)
                if stage == "dormant":
                    if g.r.random() < 0.18:
                        g.blade(m, dirv(la, -0.3), 0.05, 0.04, 0.01, BIL_AUTUMN, shape="oval", flat=True)
                    continue
                g.blade(m, dirv(la, 0.15), 0.065, 0.05, 0.005, BIL_LEAF, shape="oval", flat=True)
                if stage == "flowering" and (s + leafn) % 2 == 0:
                    g.put(m[0] + math.cos(la) * 0.03, m[1] - 0.025, m[2] + math.sin(la) * 0.03, g.pick(BIL_FLOWER))
                if stage == "fruiting" and (s + leafn + var) % 3 != 0:
                    g.put(m[0] + math.cos(la) * 0.03, m[1] - 0.025, m[2] + math.sin(la) * 0.03, g.pick(BIL_BERRY))
            p = q
            ya += g.r.choice((-1, 1)) * g.r.uniform(0.5, 1.0)
            pitch = math.radians(g.r.uniform(48, 78))
    return g


GORSE_WOOD = [(112, 92, 68), (98, 80, 58), (124, 102, 76)]
GORSE_DEAD = [(128, 106, 72), (114, 94, 62), (140, 118, 82)]
GORSE_SPINE = [(60, 98, 52), (70, 110, 58), (52, 86, 46), (78, 118, 62)]
GORSE_TIP = [(104, 138, 76), (116, 148, 84)]
GORSE_FLOWER = [(248, 206, 36), (240, 190, 24), (252, 220, 70)]


def gorse(stage, var):
    """Gorse (furze): a dense head-high evergreen mound of dark green spines,
    brown and dead inside and at its foot, studded with bright yellow flowers
    (a few in any month, the whole bush in spring)."""
    g = Grid(0.05, 2200 + var)
    grow = {"young": 0.35, "mature": 1.0, "flowering": 1.0}[stage]
    n = 4 if stage == "young" else 10
    h = 1.5 * grow
    flower = {"young": 0.0, "mature": 0.07, "flowering": 0.55}[stage]
    for k, a in enumerate(ring(g, n)):
        inner = k % 3 == 0
        r0 = g.r.uniform(0.0, 0.12 * grow)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        d = dirv(a, math.radians(g.r.uniform(76, 88) if inner else g.r.uniform(50, 68)))
        ln = h * g.r.uniform(0.8, 1.0) * (1.0 if inner else 0.95)
        bend = ln * 0.1
        g.curve(base, d, ln, bend, GORSE_WOOD, w=0.0 if stage == "young" else 0.06)
        shoots = max(4, int(ln / 0.075))
        for s in range(shoots):
            t = 0.2 + 0.8 * (s + g.r.random()) / shoots
            p = _on_cane(base, d, ln, bend, t)
            ya = a + g.r.uniform(-2.2, 2.2)
            sl = g.r.uniform(0.18, 0.34) * (0.6 if stage == "young" else 1.0)
            sd = dirv(ya, math.radians(g.r.uniform(10, 70)))
            dead = t < 0.42 and stage != "young" and g.r.random() < 0.75
            steps = max(2, int(sl / (g.v * 0.8)))
            for q in range(steps + 1):
                u = q / steps
                x, y, z = p[0] + sd[0] * sl * u, p[1] + sd[1] * sl * u, p[2] + sd[2] * sl * u
                col = g.pick(GORSE_DEAD) if dead else g.pick(GORSE_TIP if u > 0.85 else GORSE_SPINE)
                g.put(x, y, z, col, keep=u < 0.3)
                if not dead and u > 0.3:
                    # spines bristling off the shoot
                    g.put(x + g.r.choice((-1, 0, 1)) * g.v, y + g.r.choice((-1, 0, 1)) * g.v, z + g.r.choice((-1, 0, 1)) * g.v,
                          g.pick(GORSE_SPINE), keep=True)
                    if u > 0.45 and g.r.random() < flower:
                        g.put(x + g.r.choice((-1, 0, 1)) * g.v, y + g.v, z + g.r.choice((-1, 0, 1)) * g.v, g.pick(GORSE_FLOWER))
    return g


BRACKEN_STALK = [(150, 158, 84), (138, 146, 76)]
BRACKEN_LEAF = [(86, 142, 58), (98, 154, 66), (76, 128, 52)]
BRACKEN_CROZIER = [(150, 150, 92), (164, 142, 98), (136, 138, 80)]
BRACKEN_DEAD = [(172, 100, 46), (152, 84, 40), (188, 116, 58), (138, 78, 40)]


def _frond(g, top, a, length, pitch, droop, cols, stalk, gaps=0.0):
    """A bracken frond's blade from the head of its stalk: a triangle of paired
    side fronds, longest at the foot, each one toothed."""
    d = dirv(a, pitch)
    g.curve(top, d, length, droop, stalk)
    pairs = max(4, int(length / 0.085))
    for s in range(pairs):
        t = 0.06 + 0.9 * s / pairs
        p = _on_cane(top, d, length, droop, t)
        pl = length * 0.62 * (1.0 - t) ** 0.85 + 0.05
        for side in (-1, 1):
            if gaps and g.r.random() < gaps:
                continue
            g.blade(p, dirv(a + side * 1.32, -0.12), pl, max(0.09, pl * 0.34), pl * 0.2, cols, shape="lance", tooth=1, flat=True)


def bracken(stage, var):
    """Bracken: curled croziers in spring; in summer waist-to-chest-high stalks
    that each bend over into one broad triangular frond; rust-orange and
    slumping from autumn through winter."""
    g = Grid(0.04, 2300 + var)
    n = {"young": 5, "mature": 5, "dormant": 4}[stage]
    for a in ring(g, n):
        r0 = g.r.uniform(0.05, 0.3)
        base = (math.cos(a + 2.0) * r0, 0.0, math.sin(a + 2.0) * r0)
        if stage == "young":
            h = g.r.uniform(0.22, 0.42)
            top = (base[0] + math.cos(a) * 0.04, h, base[2] + math.sin(a) * 0.04)
            g.line(base, top, BRACKEN_CROZIER)
            # the crozier: a tight curl nodding over
            for u in range(5):
                ang = u * 1.1
                g.put(top[0] + math.cos(a) * 0.04 * (1 - math.cos(ang)), top[1] + 0.04 * math.sin(ang), top[2] + math.sin(a) * 0.04 * (1 - math.cos(ang)),
                      g.pick(BRACKEN_CROZIER))
            continue
        dead = stage == "dormant"
        h = g.r.uniform(0.65, 1.1) * (0.6 if dead else 1.0)
        lean = dirv(a, math.radians(g.r.uniform(72, 84)))
        top = (base[0] + lean[0] * h, lean[1] * h, base[2] + lean[2] * h)
        g.line(base, top, BRACKEN_DEAD if dead else BRACKEN_STALK)
        if dead:
            _frond(g, top, a, g.r.uniform(0.6, 0.8), math.radians(-8), 0.22, BRACKEN_DEAD, BRACKEN_DEAD, gaps=0.25)
        else:
            _frond(g, top, a, g.r.uniform(0.7, 0.95), math.radians(g.r.uniform(18, 34)), 0.26, BRACKEN_LEAF, BRACKEN_STALK)
    return g


COTTON_LEAF = [(72, 112, 64), (82, 124, 70), (64, 102, 58)]
COTTON_TIP = [(156, 94, 62), (140, 82, 56)]
COTTON_STALK = [(128, 142, 84), (116, 130, 76)]
COTTON_TUFT = [(248, 248, 242), (236, 236, 230), (252, 252, 250)]
COTTON_DEAD = [(172, 132, 86), (152, 106, 72), (190, 152, 102)]


def cotton_grass(stage, var):
    """Cotton grass: a tussock of narrow dark leaves with red-brown tips, and
    in early summer white cotton tufts nodding on stalks above it; a straw and
    rust tussock in winter."""
    g = Grid(0.02, 2400 + var)
    grow = {"young": 0.5, "mature": 1.0, "seeding": 1.0, "dormant": 0.85}[stage]
    n = 14 if stage == "young" else 34
    dead = stage == "dormant"
    for a in ring(g, n):
        r0 = g.r.uniform(0.0, 0.07)
        base = (math.cos(a + 1.0) * r0, 0.0, math.sin(a + 1.0) * r0)
        ln = g.r.uniform(0.24, 0.42) * grow
        cols = (lambda t: g.pick(COTTON_DEAD)) if dead else (lambda t: g.pick(COTTON_TIP if t > 0.8 else COTTON_LEAF))
        g.curve(base, dirv(a, math.radians(g.r.uniform(52, 86))), ln, ln * g.r.uniform(0.15, 0.4), cols)
    if stage == "seeding":
        for a in ring(g, 6 + var):
            r0 = g.r.uniform(0.01, 0.06)
            base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
            h = g.r.uniform(0.38, 0.52)
            top = (base[0] + math.cos(a) * 0.06, h, base[2] + math.sin(a) * 0.06)
            g.line(base, top, COTTON_STALK)
            g.ball((top[0], top[1] + 0.01, top[2]), 0.032, COTTON_TUFT, squash=0.8)
            # the tuft nods to one side
            g.put(top[0] + math.cos(a) * 0.03, top[1] - 0.02, top[2] + math.sin(a) * 0.03, g.pick(COTTON_TUFT))
            g.put(top[0] + math.cos(a) * 0.04, top[1] - 0.04, top[2] + math.sin(a) * 0.04, g.pick(COTTON_TUFT))
    return g


# --- fen and bog (Block's biome plan, number 2; Kyle, 2026-12-23) ---------------
# Cotton grass above and sphagnum (tools/items) are shared with the moor.

CRAN_STEM = [(126, 74, 58), (112, 64, 52)]
CRAN_LEAF = [(52, 96, 62), (60, 108, 68), (46, 86, 56)]
CRAN_WINTER = [(112, 62, 58), (96, 58, 52), (74, 84, 58)]
CRAN_FLOWER = [(236, 150, 178), (226, 128, 164)]
CRAN_BERRY = [(196, 30, 44), (176, 22, 38), (214, 52, 60)]


def cranberry(stage, var):
    """Cranberry: thread-thin red stems creeping flat over the moss with tiny
    dark evergreen leaves; small pink turned-back flowers on hair stalks; big
    red berries lying on the moss from autumn, kept through winter while the
    leaves go wine-red."""
    g = Grid(0.02, 2500 + var)
    n = 4 if stage == "young" else 9
    reach = 0.16 if stage == "young" else 0.34
    leaf = CRAN_WINTER if stage == "dormant" else CRAN_LEAF
    for a in ring(g, n):
        p = (0.0, 0.02, 0.0)
        ya = a
        segs = 5
        for s in range(segs):
            ln = reach / segs * g.r.uniform(0.8, 1.2)
            q = (p[0] + math.cos(ya) * ln, 0.02 + (0.02 if s % 2 else 0.0), p[2] + math.sin(ya) * ln)
            g.line(p, q, CRAN_STEM)
            for side in (-1, 1):
                m = ((p[0] + q[0]) / 2 + math.cos(ya + side * 1.57) * 0.02, q[1] + 0.02, (p[2] + q[2]) / 2 + math.sin(ya + side * 1.57) * 0.02)
                g.put(m[0], m[1], m[2], g.pick(leaf))
                if g.r.random() < 0.5:
                    g.put(m[0] + math.cos(ya) * 0.02, m[1], m[2] + math.sin(ya) * 0.02, g.pick(leaf))
            if s >= 2 and stage == "flowering" and g.r.random() < 0.55:
                g.line((q[0], q[1], q[2]), (q[0], q[1] + 0.07, q[2]), CRAN_STEM)
                g.put(q[0], q[1] + 0.08, q[2], g.pick(CRAN_FLOWER))
                g.put(q[0] + 0.02, q[1] + 0.06, q[2], g.pick(CRAN_FLOWER))
            if s >= 1 and stage in ("fruiting", "dormant") and g.r.random() < (0.6 if stage == "fruiting" else 0.3):
                b = (q[0] + g.r.uniform(-0.03, 0.03), 0.03, q[2] + g.r.uniform(-0.03, 0.03))
                g.ball(b, 0.024, CRAN_BERRY)
            p = q
            ya += g.r.uniform(-0.7, 0.7)
    return g


MYRTLE_WOOD = [(122, 70, 50), (106, 60, 44), (138, 82, 56)]
MYRTLE_LEAF = [(108, 132, 96), (120, 144, 104), (96, 122, 88)]
MYRTLE_TIP = [(140, 158, 110), (150, 166, 116)]
MYRTLE_CATKIN = [(212, 132, 48), (196, 110, 40), (226, 152, 66)]
MYRTLE_BUD = [(150, 84, 52), (166, 98, 58)]


def bog_myrtle(stage, var):
    """Bog myrtle (sweet gale): a waist-high bush of straight red-brown twigs;
    orange-brown catkins on the bare twig ends in spring; then narrow
    grey-green leaves, wider toward the tip, held upright; bare red twigs with
    fat buds in winter."""
    g = Grid(0.03, 2600 + var)
    grow = {"young": 0.45, "mature": 1.0, "flowering": 1.0, "dormant": 1.0}[stage]
    n = 4 if stage == "young" else 9
    for a in ring(g, n):
        r0 = g.r.uniform(0.0, 0.08)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = 0.95 * grow * g.r.uniform(0.75, 1.08)
        d = dirv(a, math.radians(g.r.uniform(62, 84)))
        bend = h * 0.06
        g.curve(base, d, h, bend, MYRTLE_WOOD)
        shoots = [(base, d, h, bend, 0.35)]
        if stage != "young":
            for t in (0.45, 0.65, 0.8):
                p = _on_cane(base, d, h, bend, t)
                ya = a + g.r.choice((-1, 1)) * g.r.uniform(0.7, 1.6)
                d2 = dirv(ya, math.radians(g.r.uniform(48, 72)))
                l2 = h * (1.0 - t) * g.r.uniform(0.8, 1.2) + 0.08
                g.curve(p, d2, l2, 0.0, MYRTLE_WOOD)
                shoots.append((p, d2, l2, 0.0, 0.2))
        for (sb, sd, sl, sbend, bare) in shoots:
            steps = max(2, int(sl * (1.0 - bare) / 0.06))
            for k in range(steps + 1):
                t = bare + (1.0 - bare) * k / steps
                p = _on_cane(sb, sd, sl, sbend, t)
                la = a + k * 2.4
                if stage in ("young", "mature"):
                    g.blade(p, dirv(la, math.radians(48)), 0.09, 0.045, 0.0, MYRTLE_TIP if t > 0.85 else MYRTLE_LEAF, shape="oval")
                elif stage == "flowering" and t > 0.55:
                    q = (p[0] + math.cos(la) * 0.03, p[1], p[2] + math.sin(la) * 0.03)
                    g.line(q, (q[0], q[1] + 0.05, q[2]), MYRTLE_CATKIN, w=0.03 if k % 2 else 0)
                elif stage == "dormant" and t > 0.6 and k % 2 == 0:
                    g.put(p[0] + math.cos(la) * 0.03, p[1], p[2] + math.sin(la) * 0.03, g.pick(MYRTLE_BUD))
    return g


BEAN_STALK = [(96, 140, 74), (86, 128, 66)]
BEAN_LEAF = [(84, 150, 76), (96, 162, 84), (76, 138, 68)]
BEAN_BUD = [(232, 150, 168), (220, 132, 154)]
BEAN_FLOWER = [(248, 244, 240), (238, 230, 232), (252, 250, 246)]
BEAN_DEAD = [(108, 84, 52), (92, 72, 46), (124, 98, 60)]


def bogbean(stage, var):
    """Bogbean: three broad smooth leaflets held clear of the water on thick
    stalks, like a broad bean's; a spike of frilly white stars, pink in bud;
    brown rotted stubs in winter. Stands in the pools' edges."""
    g = Grid(0.025, 2700 + var)
    if stage == "dormant":
        for a in ring(g, 5):
            r0 = g.r.uniform(0.04, 0.16)
            base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
            g.curve(base, dirv(a, math.radians(g.r.uniform(30, 70))), g.r.uniform(0.08, 0.2), 0.05, BEAN_DEAD, w=0.03)
        return g
    grow = 0.55 if stage == "young" else 1.0
    n = 3 if stage == "young" else 6
    for a in ring(g, n):
        r0 = g.r.uniform(0.05, 0.2)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = g.r.uniform(0.14, 0.34) * grow
        top = g.curve(base, dirv(a, math.radians(g.r.uniform(58, 80))), h, 0.01, BEAN_STALK)
        size = 0.13 * grow
        for off in (-2.1, 0.0, 2.1):
            g.blade(top, dirv(a + off, math.radians(12)), size, size * 0.62, size * 0.15, BEAN_LEAF, shape="oval", flat=True)
    if stage == "flowering":
        for k in range(1 + var):
            a = g.r.uniform(0, math.tau)
            base = (math.cos(a) * 0.05, 0.0, math.sin(a) * 0.05)
            h = g.r.uniform(0.48, 0.58)
            top = g.curve(base, dirv(a, math.radians(84)), h, 0.0, BEAN_STALK)
            for s in range(7):
                y = top[1] - 0.16 + s * 0.028
                la = s * 2.4
                r = 0.05 * (1.0 - s / 9.0)
                cols = BEAN_BUD if s >= 5 else BEAN_FLOWER
                g.put(top[0] + math.cos(la) * r, y, top[2] + math.sin(la) * r, g.pick(cols))
                g.put(top[0] + math.cos(la) * (r - 0.025), y, top[2] + math.sin(la) * (r - 0.025), g.pick(cols))
                g.put(top[0] + math.cos(la + 2.0) * r * 0.8, y + 0.01, top[2] + math.sin(la + 2.0) * r * 0.8, g.pick(cols))
            g.put(top[0], top[1] + 0.02, top[2], g.pick(BEAN_BUD))
    return g


SEDGE_LEAF = [(146, 172, 82), (132, 160, 72), (160, 184, 92), (122, 150, 68)]
SEDGE_OLD = [(170, 150, 92), (154, 134, 80), (186, 166, 104)]
SEDGE_FOOT = [(84, 66, 46), (72, 58, 42), (96, 76, 52)]
SEDGE_SPIKE = [(86, 60, 40), (70, 50, 36), (104, 74, 46)]
SEDGE_DEAD = [(184, 162, 100), (168, 146, 88), (198, 178, 116), (150, 128, 78)]


def sedge(stage, var):
    """Tussock sedge: a fountain of sharp-edged yellow-green leaves arching
    out from a dark fibrous stool that stands clear of the wet, last year's
    straw hanging round it like a skirt; dark brown spikes on stiff stalks in
    early summer; all straw in winter."""
    g = Grid(0.025, 2800 + var)
    grow = {"young": 0.5, "mature": 1.0, "flowering": 1.0, "dormant": 0.9}[stage]
    dead = stage == "dormant"
    foot = 0.0 if stage == "young" else g.r.uniform(0.16, 0.24)
    fr = 0.09
    if foot > 0:
        m = int(fr / g.v) + 1
        for yy in range(int(foot / g.v) + 1):
            for xx in range(-m, m + 1):
                for zz in range(-m, m + 1):
                    if math.hypot(xx, zz) * g.v <= fr * (1.0 - 0.25 * yy * g.v / foot):
                        g.put(xx * g.v, yy * g.v, zz * g.v, g.pick(SEDGE_FOOT))
        for a in ring(g, 16):   # the skirt of old leaves
            base = (math.cos(a) * fr * 0.8, foot, math.sin(a) * fr * 0.8)
            g.curve(base, dirv(a, math.radians(g.r.uniform(-5, 20))), g.r.uniform(0.2, 0.32), g.r.uniform(0.14, 0.24), SEDGE_OLD)
    n = 12 if stage == "young" else 30
    for a in ring(g, n):
        r0 = g.r.uniform(0.0, fr * 0.8)
        base = (math.cos(a + 0.7) * r0, foot, math.sin(a + 0.7) * r0)
        ln = g.r.uniform(0.45, 0.75) * grow
        g.curve(base, dirv(a, math.radians(g.r.uniform(48, 84))), ln, ln * g.r.uniform(0.2, 0.5), SEDGE_DEAD if dead else SEDGE_LEAF)
    if stage == "flowering":
        for a in ring(g, 4 + var):
            base = (math.cos(a) * 0.03, foot, math.sin(a) * 0.03)
            d = dirv(a, math.radians(g.r.uniform(64, 82)))
            h = g.r.uniform(0.55, 0.78)
            g.curve(base, d, h, 0.02, SEDGE_LEAF)
            for t in (0.8, 1.0):
                p = _on_cane(base, d, h, 0.02, t)
                g.line(p, (p[0], p[1] + 0.07, p[2]), SEDGE_SPIKE)
                g.put(p[0] + g.v, p[1] + 0.03, p[2], g.pick(SEDGE_SPIKE))
    return g


SNAG_WOOD = [(142, 138, 130), (128, 124, 116), (156, 152, 144), (116, 112, 104)]
SNAG_DARK = [(84, 78, 70), (70, 66, 60)]
SNAG_BARK = [(108, 84, 66), (96, 74, 58)]
SNAG_LICHEN = [(150, 170, 140), (136, 158, 128)]


def bog_pine_snag(stage, var):
    """A bog pine that drowned as the moss rose round it: a thin, leaning,
    silver-grey trunk three or four metres tall with the bark mostly gone, a
    snapped top and a few bare broken branch stubs; grey-green lichen on the
    weather side."""
    g = Grid(0.08, 2900 + var)
    h = 3.2 + 0.9 * var
    lean_a = g.r.uniform(0, math.tau)
    lean = 0.35 + 0.15 * var
    n = int(h / (g.v * 0.5))
    for s in range(n + 1):
        t = s / n
        c = (math.cos(lean_a) * lean * t * t, h * t, math.sin(lean_a) * lean * t * t)
        r = 0.15 * (1.0 - 0.6 * t)
        m = int(r / g.v) + 1
        for xx in range(-m, m + 1):
            for zz in range(-m, m + 1):
                if math.hypot(xx, zz) * g.v <= r:
                    col = g.pick(SNAG_BARK) if (t < 0.22 and g.r.random() < 0.6) else g.pick(SNAG_DARK if g.r.random() < 0.08 else SNAG_WOOD)
                    if xx > 0 and g.r.random() < 0.12:
                        col = g.pick(SNAG_LICHEN)
                    g.put(c[0] + xx * g.v, c[1], c[2] + zz * g.v, col)
    # a splintered top
    top = (math.cos(lean_a) * lean, h, math.sin(lean_a) * lean)
    g.line(top, (top[0] + 0.05, h + 0.3, top[2]), SNAG_WOOD)
    for k in range(7 + var):
        t = g.r.uniform(0.35, 0.95)
        c = (math.cos(lean_a) * lean * t * t, h * t, math.sin(lean_a) * lean * t * t)
        a = g.r.uniform(0, math.tau)
        ln = g.r.uniform(0.3, 0.9) * (1.15 - t)
        tip = g.curve(c, dirv(a, math.radians(g.r.uniform(-10, 30))), ln, ln * 0.25, SNAG_WOOD, w=0.1 if ln > 0.5 else 0)
        if ln > 0.5:
            g.curve(tip, dirv(a + g.r.uniform(-1, 1), math.radians(g.r.uniform(0, 40))), ln * 0.5, 0.05, SNAG_WOOD)
    return g


# --- mushrooms (Block, 2026-12-22: mushrooms with dangerous look-alikes) ----------
# A stand is a little group of fruiting bodies on the ground, shown only in
# its season ("fruiting"); out of season nothing shows. Look-alikes share a
# silhouette and differ in the details a careful look finds: the field
# mushroom's pink-brown gills and plain foot against the death cap's white
# gills, skirt and cupped bulb; the chanterelle's blunt ridges and solid
# yolk colour against the false chanterelle's thin orange gills and darker
# middle; the cep's brown bun and fat netted stem against the fly agaric's
# red, warted cap; the morel's honeycomb cone against the false morel's
# brain-folded lumps.

def _stem(g, base, h, r, cols, lean=(0.0, 0.0), bulb=0.0, top_r=None):
    """A round stem from base up h metres, radius r (top_r at the top), leaning
    by lean (dx, dz at the top); bulb swells its foot by that many metres."""
    top_r = r if top_r is None else top_r
    n = max(2, int(h / g.v))
    for s in range(n + 1):
        t = s / n
        rr = r + (top_r - r) * t + bulb * max(0.0, 1.0 - t * 3.0) ** 1.5
        c = (base[0] + lean[0] * t, base[1] + h * t, base[2] + lean[1] * t)
        m = int(rr / g.v) + 1
        for a in range(-m, m + 1):
            for b in range(-m, m + 1):
                if math.hypot(a, b) * g.v <= rr + g.v * 0.3:
                    g.put(c[0] + a * g.v, c[1], c[2] + b * g.v, g.pick(cols))
    return (base[0] + lean[0], base[1] + h, base[2] + lean[1])


def _cap(g, top, r, cols, under, dome=0.5, funnel=0.0, spots=None, gills_r=0.85, lip=0.0):
    """A round cap centred over top, radius r. dome: height as a share of r
    (a bun or a flat plate); funnel > 0 dips the middle instead (a trumpet).
    under: the gill or pore colour seen from below; spots: white warts."""
    m = int(r / g.v) + 1
    for a in range(-m, m + 1):
        for b in range(-m, m + 1):
            d = math.hypot(a, b) * g.v
            if d > r:
                continue
            k = d / r
            if funnel > 0.0:
                y = top[1] + r * funnel * (k ** 1.4) - lip * max(0.0, k - 0.85) * 4.0 * r
            else:
                y = top[1] + r * dome * (1.0 - k ** 2) ** 0.6
            x, z = top[0] + a * g.v, top[2] + b * g.v
            col = g.pick(cols)
            if spots and g.r.random() < 0.16 and k < 0.9:
                col = g.pick(spots)
            g.put(x, y, z, col)
            # the cap's flesh down to its underside, which shows the gills or pores
            # a trumpet's underside runs down into the stem; a cap's is flat
            base_y = (y - g.v - (1.0 - k) * r * 0.9) if funnel > 0.0 else top[1]
            yy = y - g.v
            while yy >= base_y - g.v * 0.5:
                g.put(x, yy, z, g.pick(under) if (yy < base_y + g.v * 0.5 and k < gills_r + 0.1) else col, keep=True)
                yy -= g.v


def _ring(g, at, r, cols):
    """A skirt or ring round the stem at `at`, hanging a cell."""
    m = int(r / g.v) + 1
    for a in range(-m, m + 1):
        for b in range(-m, m + 1):
            d = math.hypot(a, b) * g.v
            if r * 0.55 <= d <= r:
                g.put(at[0] + a * g.v, at[1], at[2] + b * g.v, g.pick(cols))
                if d > r * 0.8:
                    g.put(at[0] + a * g.v, at[1] - g.v, at[2] + b * g.v, g.pick(cols))


def _cup(g, base, r, h, cols):
    """The torn sac round a death cap's bulb (the volva), open at the top."""
    n = max(1, int(h / g.v))
    for s in range(n + 1):
        y = base[1] + s * g.v
        m = int(r / g.v) + 1
        for a in range(-m, m + 1):
            for b in range(-m, m + 1):
                d = math.hypot(a, b) * g.v
                if r - g.v * 1.1 <= d <= r and (s < n or g.r.random() < 0.6):
                    g.put(base[0] + a * g.v, y, base[2] + b * g.v, g.pick(cols))


SINGLE = False
CELL = 0.008   # mushroom cell size (m)


def _group(g, var, count, spread):
    """Where the bodies of a stand stand: [(base, size 0.6-1.1)], the first
    the biggest, the rest round it."""
    out = [((0.0, 0.0, 0.0), 1.0)]
    if SINGLE:   # one body alone (tools/items/mushrooms_art.py: the picked mushroom)
        return out
    for a in ring(g, count - 1, 0.8)[: count - 1]:
        rr = g.r.uniform(spread * 0.5, spread)
        out.append(((math.cos(a) * rr, 0.0, math.sin(a) * rr), g.r.uniform(0.55, 0.95)))
    return out


FIELD_CAP = [(246, 240, 226), (238, 232, 216), (250, 246, 236)]
FIELD_GILL = [(176, 108, 104), (150, 86, 80), (120, 78, 64)]   # pink going chocolate
FIELD_STEM = [(240, 236, 224), (230, 226, 212)]
DEATH_CAP = [(188, 196, 136), (176, 186, 124), (204, 208, 156)]   # pale olive-green
DEATH_GILL = [(248, 248, 240), (240, 240, 232)]
DEATH_STEM = [(244, 244, 234), (234, 236, 224)]
CHANT_CAP = [(240, 178, 40), (232, 168, 34), (246, 188, 54)]   # egg-yolk
CHANT_RIDGE = [(226, 160, 36), (236, 172, 48)]
FALSE_CHANT_CAP = [(236, 120, 26), (224, 108, 20), (210, 96, 22)]   # orange, darker middle
FALSE_CHANT_MID = [(168, 76, 22), (156, 68, 20)]
FALSE_CHANT_GILL = [(244, 136, 38), (232, 124, 30)]
CEP_CAP = [(140, 92, 56), (128, 82, 48), (152, 102, 62)]
CEP_RIM = [(206, 178, 132)]
CEP_PORE = [(226, 214, 150), (214, 202, 136)]
CEP_STEM = [(232, 220, 192), (222, 208, 178), (212, 198, 168)]
FLY_CAP = [(214, 40, 30), (200, 32, 26), (226, 58, 38)]
FLY_SPOT = [(248, 244, 232), (240, 236, 222)]
FLY_GILL = [(248, 246, 236)]
FLY_STEM = [(246, 244, 234), (236, 234, 222)]
MOREL_CAP = [(170, 140, 96), (150, 122, 82), (188, 160, 112)]
MOREL_PIT = [(98, 76, 50), (84, 64, 42)]
MOREL_STEM = [(238, 228, 200), (228, 218, 188)]
FALSE_MOREL_CAP = [(138, 62, 44), (122, 52, 36), (150, 74, 52)]
FALSE_MOREL_FOLD = [(92, 38, 28), (80, 32, 24)]
FALSE_MOREL_STEM = [(232, 222, 206), (220, 210, 192)]


def _bodies(fn, stage, var, seed, count, spread):
    g = Grid(CELL, seed + var)
    if stage != "fruiting":
        return g
    n = count[var - 1]
    for k, (base, size) in enumerate(_group(g, var, n, spread)):
        fn(g, base, size, k)
    return g


def field_mushroom(stage, var):
    def one(g, base, s, k):
        top = _stem(g, base, 0.045 * s, 0.011 * s, FIELD_STEM, lean=(g.r.uniform(-0.006, 0.006), g.r.uniform(-0.006, 0.006)))
        _ring(g, (top[0], top[1] - 0.012 * s, top[2]), 0.017 * s, FIELD_STEM)
        _cap(g, top, 0.045 * s, FIELD_CAP, FIELD_GILL, dome=0.5)
    return _bodies(one, stage, var, 2000, (3, 5), 0.14)


def death_cap(stage, var):
    def one(g, base, s, k):
        _cup(g, base, 0.02 * s, 0.022 * s, DEATH_GILL)
        top = _stem(g, base, 0.085 * s, 0.01 * s, DEATH_STEM, bulb=0.01 * s, lean=(g.r.uniform(-0.008, 0.008), g.r.uniform(-0.008, 0.008)))
        _ring(g, (top[0], top[1] - 0.016 * s, top[2]), 0.022 * s, DEATH_STEM)
        _cap(g, top, 0.05 * s, DEATH_CAP, DEATH_GILL, dome=0.42)
    return _bodies(one, stage, var, 2100, (2, 4), 0.16)


def chanterelle(stage, var):
    def one(g, base, s, k):
        top = _stem(g, base, 0.03 * s, 0.008 * s, CHANT_CAP, top_r=0.01 * s, lean=(g.r.uniform(-0.01, 0.01), g.r.uniform(-0.01, 0.01)))
        _cap(g, top, 0.035 * s, CHANT_CAP, CHANT_RIDGE, funnel=0.45, lip=0.08, gills_r=1.0)
    return _bodies(one, stage, var, 2200, (5, 7), 0.13)


def false_chanterelle(stage, var):
    def one(g, base, s, k):
        top = _stem(g, base, 0.035 * s, 0.005 * s, FALSE_CHANT_GILL, lean=(g.r.uniform(-0.008, 0.008), g.r.uniform(-0.008, 0.008)))
        _cap(g, top, 0.03 * s, FALSE_CHANT_CAP, FALSE_CHANT_GILL, funnel=0.3, lip=0.12)
        _cap(g, (top[0], top[1] + 0.03 * s * 0.3 * 0.1, top[2]), 0.01 * s, FALSE_CHANT_MID, FALSE_CHANT_MID, funnel=0.0, dome=0.05)
    return _bodies(one, stage, var, 2300, (5, 7), 0.13)


def cep(stage, var):
    def one(g, base, s, k):
        top = _stem(g, base, 0.06 * s, 0.016 * s, CEP_STEM, bulb=0.012 * s, top_r=0.013 * s)
        _cap(g, top, 0.06 * s, CEP_CAP, CEP_PORE, dome=0.62, gills_r=0.9)
        _ring(g, (top[0], top[1] + 0.001, top[2]), 0.061 * s, CEP_RIM)
    return _bodies(one, stage, var, 2400, (2, 3), 0.16)


def fly_agaric(stage, var):
    def one(g, base, s, k):
        _stem(g, base, 0.02 * s, 0.018 * s, FLY_SPOT, top_r=0.012 * s)
        top = _stem(g, base, 0.1 * s, 0.011 * s, FLY_STEM, bulb=0.012 * s)
        _ring(g, (top[0], top[1] - 0.018 * s, top[2]), 0.022 * s, FLY_STEM)
        _cap(g, top, 0.06 * s, FLY_CAP, FLY_GILL, dome=0.38 if k == 0 else 0.7, spots=FLY_SPOT)
    return _bodies(one, stage, var, 2500, (2, 3), 0.18)


def _honeycomb(g, base, h, r, cols, pits, fold=False):
    """A morel's tall cone of ridges and pits (fold: a false morel's brain lumps)."""
    n = max(2, int(h / g.v))
    for s in range(n + 1):
        t = s / n
        if fold:
            rr = r * (0.75 + 0.35 * math.sin(t * math.pi)) * (1.0 + 0.2 * math.sin(s * 1.7))
        else:
            rr = r * (1.0 - t ** 1.6 * 0.85)
        y = base[1] + h * t
        m = int(rr / g.v) + 1
        for a in range(-m, m + 1):
            for b in range(-m, m + 1):
                d = math.hypot(a, b) * g.v
                if d <= rr and d >= rr - g.v * 2.2:
                    pit = ((a + s // 2) % 3 == 0 and (b + s) % 3 == 0) if not fold else ((a * 2 + b + s) % 5 == 0)
                    g.put(base[0] + a * g.v, y, base[2] + b * g.v, g.pick(pits if pit else cols))
                elif d < rr - g.v * 2.2:
                    g.put(base[0] + a * g.v, y, base[2] + b * g.v, g.pick(pits), keep=True)


def morel(stage, var):
    def one(g, base, s, k):
        top = _stem(g, base, 0.035 * s, 0.012 * s, MOREL_STEM)
        _honeycomb(g, (top[0], top[1] - g.v, top[2]), 0.065 * s, 0.022 * s, MOREL_CAP, MOREL_PIT)
    return _bodies(one, stage, var, 2600, (3, 4), 0.14)


def false_morel(stage, var):
    def one(g, base, s, k):
        top = _stem(g, base, 0.03 * s, 0.013 * s, FALSE_MOREL_STEM)
        _honeycomb(g, (top[0], top[1] - g.v, top[2]), 0.045 * s, 0.03 * s, FALSE_MOREL_CAP, FALSE_MOREL_FOLD, fold=True)
    return _bodies(one, stage, var, 2700, (2, 4), 0.14)


SPECIES = {
    "nettle": (nettle, ["young", "mature", "flowering", "dormant"]),
    "ramps": (ramps, ["young", "mature", "flowering"]),
    "dandelion": (dandelion, ["young", "mature", "flowering", "seeding"]),
    "plantain": (plantain, ["young", "mature", "flowering"]),
    "yarrow": (yarrow, ["young", "mature", "flowering"]),
    "mullein": (mullein, ["young", "mature", "flowering", "seeding"]),
    "rushes": (rushes, ["young", "mature", "flowering", "dormant"]),
    "reeds": (reeds, ["young", "mature", "flowering", "dormant"]),
    "cattail": (cattail, ["shoot", "young", "mature", "flowering", "dormant"]),
    "hazel_coppice": (hazel_coppice, ["cut", "young", "mature", "dormant"]),
    "willow": (willow, ["cut", "young", "mature", "dormant"]),
    "raspberry": (raspberry, ["young", "mature", "flowering", "fruiting", "dormant"]),
    "blackberry": (blackberry, ["young", "mature", "flowering", "fruiting", "dormant"]),
    "elderberry": (elderberry, ["young", "mature", "flowering", "fruiting", "dormant"]),
    "wild_flax": (wild_flax, ["young", "mature", "flowering", "seeding", "dormant"]),
    "milkweed": (milkweed, ["young", "mature", "flowering", "seeding", "dormant"]),
    "heather": (heather, ["young", "mature", "flowering", "dormant"]),
    "bilberry": (bilberry, ["young", "mature", "flowering", "fruiting", "dormant"]),
    "gorse": (gorse, ["young", "mature", "flowering"]),
    "bracken": (bracken, ["young", "mature", "dormant"]),
    "cotton_grass": (cotton_grass, ["young", "mature", "seeding", "dormant"]),
    "cranberry": (cranberry, ["young", "mature", "flowering", "fruiting", "dormant"]),
    "bog_myrtle": (bog_myrtle, ["young", "mature", "flowering", "dormant"]),
    "bogbean": (bogbean, ["young", "mature", "flowering", "dormant"]),
    "sedge": (sedge, ["young", "mature", "flowering", "dormant"]),
    "bog_pine_snag": (bog_pine_snag, ["mature"]),
    "field_mushroom": (field_mushroom, ["fruiting"]),
    "death_cap": (death_cap, ["fruiting"]),
    "chanterelle": (chanterelle, ["fruiting"]),
    "false_chanterelle": (false_chanterelle, ["fruiting"]),
    "cep": (cep, ["fruiting"]),
    "fly_agaric": (fly_agaric, ["fruiting"]),
    "morel": (morel, ["fruiting"]),
    "false_morel": (false_morel, ["fruiting"]),
}


def build(only=None):
    out = {"_about": "Voxel models of the wild plants, one per growth stage and look (plant.<species>_<stage>_<n>). Made by tools/plants/plants_voxel.py; do not edit by hand."}
    for sp, (fn, stages) in SPECIES.items():
        if only and sp not in only:
            continue
        for st in stages:
            for var in (1, 2):
                out["plant.%s_%s_%d" % (sp, st, var)] = fn(st, var).entry()
    return out


if __name__ == "__main__":
    only = sys.argv[1].split(",") if len(sys.argv) > 1 else None
    data = build(only)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        f.write("{\n")
        keys = list(data.keys())
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    n = sum(len(v["c"]) for k, v in data.items() if not k.startswith("_"))
    print("wrote %s: %d models, %d cells" % (OUT, len(data) - 1, n))
