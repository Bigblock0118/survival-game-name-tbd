# Carved club, throwing stick and mallet as blocky voxel tools (Block, 2026-12-21,
# Q1080 b carved smooth even taper and rounded head, Q1081 a bark grip + peeled
# head, Q1082 a one oak look, Q1083 b all three together). Same Grid and tones as
# tools_voxel.py; drawn in the same frame (grip at the origin, head up +Y, metres)
# so HeldModels' grip and pose still fit.
# usage: python3 -I club_tools_voxel.py [out.json]   (merges club/throwing_stick/wooden_mallet entries)
import json, math, os, sys
sys.path.insert(0, "/mnt/project-files/textures/generator")
import tools_voxel as tv
from tools_voxel import Grid, WOOD, WOOD_D, WOOD_L, PEELED, PEELED_D, BARK, BARK_D

# oak tones, one look whatever the wood (Q1082 a)
HEAD = [PEELED, (204, 176, 130), (198, 170, 124), PEELED_D]
GRAIN = (176, 148, 104)
BARK_T = [BARK, (140, 104, 70), BARK_D, (156, 118, 82)]
END = (226, 204, 160)      # end grain, paler
END_RING = (200, 174, 128)
KNOT = (132, 100, 68)


def h(a, b, k, seed=0):
    return ((a * 73856093) ^ (b * 19349663) ^ (k * 83492791) ^ (seed * 2654435761)) & 0xffff


def radius_club(t):
    # t 0 (butt) .. 1 (tip): a thin grip, a smooth even swell, a rounded head
    if t < 0.12:
        return 0.021 + 0.002 * (t / 0.12)            # the butt, a hair flared
    if t < 0.92:
        u = (t - 0.12) / 0.80
        return 0.019 + 0.036 * (u ** 1.35)           # smooth even taper out to the head
    u = (t - 0.92) / 0.08
    return 0.055 * math.sqrt(max(0.0, 1.0 - u * u))  # the rounded cap


def club():
    g = Grid(0.016)
    L = 0.66
    n = int(L / g.v)
    cx = 0.06
    for s in range(n):
        y = -0.1 + s * g.v
        t = (s + 0.5) / n
        r = radius_club(t)
        for a in range(g.i(cx - r) - 1, g.i(cx + r) + 2):
            for k in range(g.i(-r) - 1, g.i(r) + 2):
                x, z = (a + .5) * g.v, (k + .5) * g.v
                d = math.hypot(x - cx, z)
                if d > r + 0.002:
                    continue
                j = s + g.i(-0.1)
                if t < 0.40:                          # bark on the grip
                    col = BARK_T[h(a, j, k) % 4]
                    if 0.36 < t < 0.40 and h(a, j, k, 7) % 3 == 0:
                        col = HEAD[h(a, j, k) % 4]    # the bark frays out into peeled wood
                else:                                  # peeled wood on the head
                    col = HEAD[h(a // 3, j // 4, k // 3, 3) % 3]
                    if d > r - g.v * 0.9 and h(a, j, k, 5) % 11 == 0:
                        col = GRAIN
                if t > 0.97:
                    col = END                          # the end grain on the tip
                    if int(d / g.v) % 2 == 1:
                        col = END_RING
                g.cell(a, j, k, col)
    # a couple of knot cells on the head, a root-knob scar low on the grip
    for (t, ang) in ((0.62, 0.8), (0.78, 3.6), (0.2, 2.2)):
        r = radius_club(t) - 0.002
        s = int(t * n)
        j = s + g.i(-0.1)
        g.cell(g.i(cx + math.cos(ang) * r), j, g.i(math.sin(ang) * r), KNOT)
    return g


def throwing_stick():
    g = Grid(0.016)
    pts = [(-0.04, -0.07), (-0.01, 0.06), (0.04, 0.15), (0.14, 0.18), (0.26, 0.17), (0.38, 0.15)]
    # a carved flat stick that swells to the middle of its bend and rounds off at each end
    total = sum(math.dist(a, b) for a, b in zip(pts, pts[1:]))
    run = 0.0
    for (a, b) in zip(pts, pts[1:]):
        seg = math.dist(a, b)
        n = max(2, int(seg / (g.v * 0.5)))
        for s in range(n + 1):
            f = s / n
            t = (run + seg * f) / total
            x = a[0] + (b[0] - a[0]) * f
            y = a[1] + (b[1] - a[1]) * f
            w = 0.018 + 0.026 * math.sin(math.pi * min(1.0, max(0.0, t))) ** 0.7   # wide waist, round tips
            for dx in (-1, 0, 1):
                pass
            g.box(x - w / 2, y - w / 2, -0.016, x + w / 2, y + w / 2, 0.016, WOOD)
        run += seg
    for (a, b, k), c in list(g.c.items()):
        x, y = (a + .5) * g.v, (b + .5) * g.v
        t = min(1.0, max(0.0, (x + 0.04) / 0.42))
        if t < 0.22:
            col = BARK_T[h(a, b, k) % 4]                # bark left on the grip end
        else:
            col = HEAD[h(a // 2, b // 2, k, 3) % 4]
            if h(a, b, k, 5) % 7 == 0:
                col = GRAIN
        if k > 0 and t >= 0.22:
            col = WOOD_L if h(a, b, k, 9) % 5 else HEAD[0]   # the flat face a shade lighter
        g.c[(a, b, k)] = col
    # end grain on the far tip
    far = max(g.c, key=lambda q: q[0])
    for (a, b, k) in list(g.c):
        if a >= far[0] - 0 and (a + .5) * g.v > 0.36:
            g.c[(a, b, k)] = END
    return g


def wooden_mallet():
    g = Grid(0.016)
    # handle: a round-ish carved shaft, bark in the hand, peeled up to the head
    for j in range(g.i(-0.11), g.i(0.30)):
        y = (j + .5) * g.v
        for a in range(-2, 2):
            for k in range(-2, 2):
                if math.hypot((a + .5) * g.v, (k + .5) * g.v) > 0.026:
                    continue
                if y < 0.06:
                    col = BARK_T[h(a, j, k) % 4]
                else:
                    col = HEAD[h(a, j, k) % 4]
                g.cell(a, j, k, col)
    # head: a cylinder of log lying along x, end grain on both faces, peeled bark
    cy, cz, R = 0.268, 0.0, 0.068
    for a in range(g.i(-0.108), g.i(0.108) + 1):
        for j in range(g.i(cy - R), g.i(cy + R) + 1):
            for k in range(g.i(cz - R), g.i(cz + R) + 1):
                y, z = (j + .5) * g.v, (k + .5) * g.v
                d = math.hypot(y - cy, z - cz)
                if d > R:
                    continue
                x = (a + .5) * g.v
                if abs(x) > 0.092:
                    col = END if int(d / g.v) % 2 == 0 else END_RING     # end grain, rings
                else:
                    col = HEAD[h(a // 3, j // 3, k // 3) % 3]
                    if d > R - g.v * 0.9 and h(a, j, k, 5) % 9 == 0:
                        col = GRAIN
                g.cell(a, j, k, col)
    # the handle's wedge showing at the top of the head
    for a in (-1, 0):
        g.cell(a, g.i(cy + R) - 0, 0, KNOT)
    return g


TOOLS = {"club": club, "throwing_stick": throwing_stick, "wooden_mallet": wooden_mallet}

if __name__ == "__main__":
    if len(sys.argv) > 1:
        out = sys.argv[1]
        d = json.load(open(out))
        for name, fn in TOOLS.items():
            d[name] = tv.entry(name, fn())
            d[name]["src"] = "tools/hand:club_tools_voxel.py:" + name
            print(name, len(d[name]["c"]), "cells")
        keys = sorted(k for k in d if not k.startswith("_"))
        res = {"_about": d["_about"]}
        for k in keys:
            res[k] = d[k]
        json.dump(res, open(out, "w"), separators=(",", ":"))
