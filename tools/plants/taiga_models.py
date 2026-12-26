"""Voxel models of the taiga's ground plants (Block's biome list, number 4;
first draft, 2026-12-24). Same Grid API as plants_voxel.py, which merges
SPECIES into voxel_plants.json:
  lingonberry     ankle-high evergreen tufts of small, glossy, dark oval
                  leaves on upright shoots; pale pink bells; clusters of
                  shiny red berries that hang on into winter
  cloudberry      single upright stalks with one or two round, wrinkled,
                  five-lobed leaves; one white flower each; one amber-orange
                  raspberry-like berry; brown and gone in winter
  reindeer_lichen a pale grey-white cushion of tiny, densely branched
                  tufts (Cladonia), a hand high; drier and greyer in winter
"""
import math

from plants_voxel import Grid, dirv, ring

LING_STEM = [(104, 82, 56), (92, 72, 50)]
LING_LEAF = [(40, 82, 40), (34, 72, 36), (48, 94, 46), (30, 64, 32)]
LING_NEW = [(70, 120, 52), (82, 132, 58)]
LING_WINTER = [(58, 60, 34), (70, 58, 36), (46, 54, 32)]   # bronzed by frost
LING_FLOWER = [(236, 196, 206), (246, 216, 222), (226, 180, 194)]
LING_BERRY = [(196, 30, 36), (178, 22, 30), (214, 44, 46)]

CLOUD_STALK = [(110, 128, 62), (98, 116, 56)]
CLOUD_LEAF = [(86, 128, 58), (74, 116, 52), (96, 140, 64)]
CLOUD_AUTUMN = [(168, 108, 52), (150, 86, 44), (182, 128, 62)]
CLOUD_DEAD = [(118, 92, 62), (104, 80, 54)]
CLOUD_FLOWER = [(244, 244, 236), (234, 234, 226)]
CLOUD_BERRY = [(232, 150, 40), (220, 132, 30), (244, 172, 64)]
CLOUD_UNRIPE = [(196, 70, 48), (180, 60, 42)]

LICHEN = [(206, 210, 196), (190, 196, 182), (218, 222, 210), (176, 184, 170)]
LICHEN_TIP = [(160, 166, 150), (150, 156, 140)]
LICHEN_DRY = [(184, 184, 172), (168, 170, 160), (196, 196, 186)]


def lingonberry(stage, var):
    g = Grid(0.02, 4310 + var)
    young = stage == "young"
    grow = 0.5 if young else 1.0
    winter = stage == "dormant"
    for j, a in enumerate(ring(g, 4 if young else 9, 1.2)):
        r0 = g.r.uniform(0.0, 0.09)
        p = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        top_h = g.r.uniform(0.12, 0.2) * grow
        q = (p[0] + g.r.uniform(-0.02, 0.02), top_h, p[2] + g.r.uniform(-0.02, 0.02))
        g.line(p, q, LING_STEM)
        # Small leaves up the shoot, alternate, held out and a little up.
        n = 4 if young else 6
        for k in range(n):
            t = 0.3 + 0.7 * k / (n - 1)
            m = (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t)
            la = a + k * 2.3 + g.r.uniform(-0.3, 0.3)
            cols = LING_WINTER if winter and g.r.random() < 0.6 else (LING_NEW if (k == n - 1 and stage == "mature") else LING_LEAF)
            g.blade(m, dirv(la, 0.25), 0.04, 0.03, 0.004, cols, shape="oval", flat=True)
        if stage == "flowering" and j % 2 == 0:
            for b in range(3):
                g.put(q[0] + math.cos(a + b * 2.1) * 0.02, q[1] - 0.01 - b * 0.008, q[2] + math.sin(a + b * 2.1) * 0.02, g.pick(LING_FLOWER))
        if stage in ("fruiting", "dormant") and (j + var) % 3 != 0:
            # A nodding cluster of red berries at the shoot's top.
            for b in range(4 if stage == "fruiting" else 2):
                ba = a + b * 1.6
                g.ball((q[0] + math.cos(ba) * 0.025, q[1] - 0.015 - (b % 2) * 0.01, q[2] + math.sin(ba) * 0.025), 0.012, LING_BERRY)
    return g


def cloudberry(stage, var):
    g = Grid(0.02, 4320 + var)
    young = stage == "young"
    grow = 0.5 if young else 1.0
    for j, a in enumerate(ring(g, 3 if young else 7, 1.5)):
        r0 = g.r.uniform(0.0, 0.14)
        p = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = g.r.uniform(0.12, 0.22) * grow
        if stage == "dormant":
            # Dead brown stalks lying over, a leaf or two left.
            tip = g.curve(p, dirv(a, math.radians(40)), h * 0.8, h * 0.3, CLOUD_DEAD)
            if g.r.random() < 0.3:
                g.blade(tip, dirv(a, -0.2), 0.05, 0.05, 0.0, CLOUD_DEAD, shape="heart", flat=True)
            continue
        q = (p[0], h, p[2])
        g.line(p, q, CLOUD_STALK)
        # One or two round, lobed leaves on side stalks, held flat.
        leaves = 1 if young else 2
        for k in range(leaves):
            la = a + k * math.pi + g.r.uniform(-0.4, 0.4)
            m = (p[0], h * (0.55 + 0.3 * k), p[2])
            cols = CLOUD_AUTUMN if (stage == "fruiting" and k == 1) else CLOUD_LEAF
            g.blade(m, dirv(la, 0.1), 0.08, 0.08, 0.005, cols, shape="heart", tooth=2, flat=True)
        if j % 2 == 0 or young:
            if stage == "flowering":
                g.disc((q[0], q[1] + 0.01, q[2]), 0.022, CLOUD_FLOWER)
            elif stage == "fruiting":
                g.ball((q[0], q[1] + 0.012, q[2]), 0.018, CLOUD_BERRY)
            elif stage == "mature" and not young and j % 4 == 0:
                g.ball((q[0], q[1] + 0.01, q[2]), 0.012, CLOUD_UNRIPE)
    return g


def reindeer_lichen(stage, var):
    g = Grid(0.015, 4330 + var)
    young = stage == "young"
    cols = LICHEN_DRY if stage == "dormant" else LICHEN
    rad = 0.09 if young else 0.19
    hgt = 0.04 if young else 0.075
    for j in range(40 if young else 150):
        a = g.r.uniform(0, math.tau)
        rr = rad * math.sqrt(g.r.random())
        p = (math.cos(a) * rr, 0.0, math.sin(a) * rr)
        # A cushion: tallest in the middle, low at its edge.
        h = hgt * (1.0 - 0.6 * (rr / rad) ** 2) * g.r.uniform(0.75, 1.1)
        top = (p[0] + g.r.uniform(-0.01, 0.01), h, p[2] + g.r.uniform(-0.01, 0.01))
        g.line(p, top, cols)
        # Branching tips, the darker ends drooping one way like a Cladonia's.
        for b in range(2):
            ba = a + g.r.uniform(-1.2, 1.2)
            tip = (top[0] + math.cos(ba) * 0.015, top[1] + 0.004, top[2] + math.sin(ba) * 0.015)
            g.line(top, tip, cols)
            g.put(tip[0], tip[1], tip[2], g.pick(LICHEN_TIP))
    return g


SPECIES = {
    "lingonberry": (lingonberry, ["young", "mature", "flowering", "fruiting", "dormant"]),
    "cloudberry": (cloudberry, ["young", "mature", "flowering", "fruiting", "dormant"]),
    "reindeer_lichen": (reindeer_lichen, ["young", "mature", "dormant"]),
}
