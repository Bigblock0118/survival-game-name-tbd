#!/usr/bin/env python3
"""Eight land animals as small-voxel models (picked by Kyle, 2026-12-28).

Raven, white-tailed eagle, adder, wolverine, pine marten, mountain hare (brown
and in its white winter coat), red squirrel and pond turtle, sculpted from the
real animals' proportions and markings the way the sea's animals are
(sea_animals_voxel.py). Needs numpy and Godot 4.8 (`godot` on PATH, or GODOT).
From the repository root:

    python3 tools/animals/land_animals_voxel.py            # all of them
    python3 tools/animals/land_animals_voxel.py raven      # just this one

Writes assets/models/land/<name>.scn (LandModels). A bird has its wings twice:
"Folded" along its body, and "WingL" and "WingR" spread; the rig shows one or
the other. Sizes are real metres, matching `size` in data/animals.json.
"""
import json
import os
import subprocess
import sys
import tempfile

import numpy as np

from sea_animals_voxel import ROOT, eye
from voxel_sculpt import Sculpt

OUT = "assets/models/land"
DARK = (0.07, 0.06, 0.06)


def coat(m, dark, mid, light, belly=None, size=0.04, below=-0.55, seed=0):
    """Fur or feathers: three shades in soft blotches with loose hairs, the
    underside in `belly`. Returns a function of how high a cell sits."""
    n = m.blotch(size, seed, (0.7, 0.7, 2.0)) * 0.6 + m.grain(seed) * 0.4

    def f(up):
        c = m.mix(n - up * 0.05, [(0.38, dark), (0.62, mid), (9, light)])
        if belly:
            c[up + (m.grain(seed + 3) - 0.5) * 0.35 < below] = m.col(belly)
        return c
    return f


def leg(m, name, x, z, hip, r, colour, foot, bend=0.0, foot_len=0.05, toes=None):
    """One leg from the hip to a flat paw, turning at the hip."""
    m.part(name, (x, hip, z))
    k = hip * 0.45
    m.fill(m.tube([(x * 0.86, hip + r[0] * 0.3, z), (x, k, z + bend), (x, 0.012, z)], r) & (m.Y >= 0), colour, name)
    paw = (np.abs(m.X - x) < r[2] * 1.35) & (m.Z > z - r[2]) & (m.Z < z + foot_len) & (m.Y >= 0) & (m.Y < r[2] * 1.3)
    m.fill(paw, foot, name)
    if toes:
        m.paint(paw & (m.Z > z + foot_len - m.v * 1.3) & (np.floor((m.X - x) / m.v + 0.5).astype(int) % 2 == 0) & (m.Y < m.v), toes, name)


def legs4(m, x, zf, zh, hip_f, hip_h, rf, rh, colour, foot, foot_len, toes=None, bend=0.03):
    for nm, z, hip, r, b in (("LegF", zf, hip_f, rf, -bend * 0.4), ("LegH", zh, hip_h, rh, -bend)):
        for s in (-1, 1):
            leg(m, nm + ("L" if s < 0 else "R"), s * x, z, hip, r, colour, foot, b, foot_len, toes)


# --- birds ------------------------------------------------------------------

def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def bird_wings(m, root, span, chord, look, folded):
    """Spread wings (WingL, WingR) built of their feathers, and the same wings
    folded along the back (Folded).

    The arm carries a bowed front edge out to the wrist. From it hang the
    secondaries, side by side with rounded tips; from the hand fan the
    primaries, the outer ones narrowing so that they stand apart as fingers
    and bend up at their tips. Two rows of coverts lie over their bases above
    and one below. `look`: flight, covert, small (three shades each), edge."""
    x0, y0, z0 = root
    ax, v, c = np.abs(m.X), m.v, chord
    # Arched: up over the arm, level again at the hand.
    layer = np.round((m.Y - y0 - 0.13 * c * np.sin(np.clip(ax / (x0 + (span - x0) * 0.75), 0, 1) * np.pi)) / v)
    wrist = (x0 + (span - x0) * 0.42, z0 + 0.3 * c)
    hand = (x0 + (span - x0) * 0.64, z0 + 0.2 * c)
    lead = [(x0 * 0.2, z0 + 0.12 * c), (x0 + (span - x0) * 0.2, z0 + 0.2 * c), wrist, hand]
    rng = np.random.default_rng(int(span * 1000))

    def feather(q, tip, w, shades, lay, narrow=1.0, curl=0.0, edge=None):
        """One feather from its quill q to its tip in plan, w its half width;
        past half way it narrows to `narrow` of that; its tip is rounded."""
        dx, dz = tip[0] - q[0], tip[1] - q[1]
        ln = float(np.hypot(dx, dz))
        t = ((ax - q[0]) * dx + (m.Z - q[1]) * dz) / (ln * ln)
        d = ((ax - q[0]) * dz - (m.Z - q[1]) * dx) / ln
        half = w * (1 - (1 - narrow) * smooth((t - 0.5) / 0.12))
        end = np.sqrt(np.clip(1 - np.clip((t * ln - (ln - half * 1.5)) / (half * 1.5), 0, 1) ** 2, 0, 1))
        on = (t >= 0) & (t <= 1) & (np.abs(d) <= half * end) & (layer == lay + np.round(curl / v * np.clip(t, 0, 1) ** 2.2))
        col = m.mix(m.grain(int(rng.integers(1, 60))) * 0.3 + float(rng.uniform(0.1, 0.55)), [(0.3, shades[0]), (0.6, shades[1]), (9, shades[2])])
        col[np.abs(d) < v * 0.5] = m.col(shades[2])              # the shaft
        col[d < -half * end + v * 0.9] = m.col(shades[0])        # shaded under its neighbour
        if edge is not None:
            col[t > 1 - 1.6 * v / ln] = m.col(edge)
        for s, nm in ((-1, "WingL"), (1, "WingR")):
            m.fill(on & (m.X * s > 0), col, nm)

    def at(t):
        """A point on the front edge, t from the shoulder (0) to the hand (1)."""
        k = min(int(t * 3), 2)
        f = t * 3 - k
        p0, p1, p2, p3 = (np.array(lead[max(min(n, 3), 0)]) for n in (k - 1, k, k + 1, k + 2))
        return tuple(0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3))

    curve = np.array([at(t) for t in np.linspace(0, 1, 60)])

    def front(x):
        """The front edge at a distance x from the middle line."""
        return (float(x), float(np.interp(x, curve[:, 0], curve[:, 1])))

    for s, nm in ((-1, "WingL"), (1, "WingR")):
        m.part(nm, (s * x0, y0, z0))
    n = 13
    step = (wrist[0] - x0 * 0.2) / n
    for i in range(n):                                          # secondaries, inner to outer
        t = i / (n - 1)
        q = front(x0 * 0.2 + step * (i + 0.5))
        feather(q, (q[0] + 0.05 * c * t, z0 - c * (0.6 - 0.1 * abs(t - 0.35))), step * 0.72, look["flight"], 0)
    n = 8
    for i in range(n):                                          # primaries, inner to outer
        t = i / (n - 1)
        q = tuple(np.array(wrist) * (1 - t) + np.array(hand) * t)
        a = np.radians(5 + 73 * t)
        reach = 0.82 * c + ((span - hand[0]) / np.sin(np.radians(72)) - 0.82 * c) * smooth(t * 1.25) - 0.13 * c * max(0.0, t - 0.8) * 5 * 0.6
        feather(q, (q[0] + np.sin(a) * reach, q[1] - np.cos(a) * reach), reach * np.radians(73 / 7) * 0.6, look["flight"], 0,
                narrow=1.0 if i < 3 else 0.5, curl=v * (0.8 + 2.4 * t))
    for row, (lay, share, shades) in enumerate(((1, 0.52, look["covert"]), (1, 0.27, look["small"]), (-1, 0.42, look["under"]))):
        n = 15
        for i in range(n):
            t = i / (n - 1)
            q = front(x0 * 0.2 + (hand[0] - x0 * 0.2) * t)
            a = np.radians(4 + 52 * max(0.0, t - 0.6) / 0.4)
            ln = c * share * (1.0 - 0.25 * t)
            feather(q, (q[0] + np.sin(a) * ln, q[1] - np.cos(a) * ln), step * 0.95, shades, lay, edge=look["edge"] if row == 0 else None)
    pts = [at(t) for t in np.linspace(0, 1, 9)]                 # the arm itself, thick at the shoulder
    for s, nm in ((-1, "WingL"), (1, "WingR")):
        arm = m.tube([(s * p[0], y0 + v * 0.2 + 0.13 * c * np.sin(min(p[0] / (x0 + (span - x0) * 0.75), 1) * np.pi), p[1]) for p in pts], [v * (2.1 - 1.1 * k / 8) for k in range(9)])
        m.fill(arm, m.mix(m.grain(9), [(0.35, look["small"][0]), (0.7, look["small"][1]), (9, look["small"][2])]), nm)

    m.part("Folded", (0, 0, 0))
    a, b, w0, h0 = folded     # shoulder point, wing tip, half width out, height
    d = np.clip((m.Z - b[2]) / (a[2] - b[2]), 0, 1)
    cy = b[1] + (a[1] - b[1]) * d
    cx = b[0] + (a[0] - b[0]) * np.sin(np.clip(d, 0, 1) * np.pi * 0.5)
    h = h0 * np.minimum(np.clip(d * 1.9 + 0.1, 0, 1), np.clip((1 - d) * 5 + 0.45, 0, 1))
    f = (np.abs(ax - cx) <= w0) & (np.abs(m.Y - cy) <= h) & (m.Z >= b[2]) & (m.Z <= a[2])
    k = (m.Y - cy) / (2 * h) + 0.5
    g = m.grain(5)
    col = m.mix(g, [(0.4, look["flight"][0]), (0.8, look["flight"][1]), (9, look["flight"][2])])
    # Long flight feathers lie along it, coverts in scalloped rows at the shoulder.
    col[np.abs((k * 5 + d * 0.8) % 1.0 - 0.5) < 0.13] = m.col(look["flight"][2])
    rows = d + 0.05 * np.abs(((k * 6) % 1.0) * 2 - 1)
    cov = m.mix(g, [(0.35, look["covert"][0]), (0.7, look["covert"][1]), (9, look["covert"][2])])
    sml = m.mix(g, [(0.35, look["small"][0]), (0.7, look["small"][1]), (9, look["small"][2])])
    col[rows > 0.5] = cov[rows > 0.5]
    col[np.abs(rows - 0.51) < 0.018] = m.col(look["edge"])
    col[rows > 0.76] = sml[rows > 0.76]
    m.fill(f, col, "Folded")


def raven():
    v = 0.0115
    m = Sculpt("raven", v, (-0.66, -0.01, -0.39), (0.66, 0.44, 0.34), 41)
    k1, k2, k3, sheen = (0.045, 0.045, 0.055), (0.075, 0.075, 0.09), (0.11, 0.115, 0.14), (0.13, 0.15, 0.23)
    f = coat(m, k1, k2, k3, size=0.03)
    body, up = m.loft([(0.17, 0.034, 0.275, 0.2), (0.12, 0.066, 0.282, 0.148), (0.04, 0.084, 0.27, 0.11), (-0.05, 0.076, 0.245, 0.112), (-0.13, 0.048, 0.212, 0.132), (-0.19, 0.028, 0.188, 0.148)], 2.1)
    m.fill(body, f(up))
    m.part("Head", (0, 0.255, 0.14))
    hd, hu = m.loft([(0.1, 0.05, 0.29, 0.17), (0.15, 0.052, 0.325, 0.205), (0.19, 0.05, 0.338, 0.236), (0.225, 0.041, 0.328, 0.252), (0.25, 0.024, 0.31, 0.262)], 2.1)
    m.fill(hd, f(hu), "Head")
    # Shaggy throat feathers, and a deep bill curved down to its tip.
    m.fill(m.ball((0, 0.222, 0.175), (0.034, 0.036, 0.04)), m.mix(m.grain(8), [(0.5, k1), (9, k3)]), "Head")
    bill, _ = m.loft([(0.23, 0.02, 0.309, 0.263), (0.27, 0.016, 0.306, 0.265), (0.3, 0.012, 0.296, 0.263), (0.32, 0.007, 0.28, 0.256)], 2.0)
    m.fill(bill, (0.055, 0.055, 0.06), "Head")
    m.paint((np.abs(m.Y - 0.284) < v * 0.5) & (m.Z > 0.24) & bill, (0.02, 0.02, 0.022), "Head")
    eye(m, 0.03, 0.302, 0.214, 0.008, "Head", ring=(0.16, 0.12, 0.09), glint=False)
    m.part("Tail", (0, 0.168, -0.15))
    # The wedge tail: longest in the middle.
    t = (np.abs(m.Y - (0.168 + (m.Z + 0.15) * 0.16)) <= v * 0.95) & (m.Z < -0.12) & (m.Z > -0.375 + np.abs(m.X) * 1.0) & (np.abs(m.X) < 0.034 - (m.Z + 0.12) * 0.2)
    m.fill(t, m.mix((np.floor(np.abs(m.X) / v + 0.5).astype(int) % 2) * 1.0, [(0.5, k2), (9, k1)]), "Tail")

    look = {"flight": (k1, (0.062, 0.062, 0.075), (0.095, 0.098, 0.118)), "covert": ((0.06, 0.062, 0.08), k2, (0.115, 0.125, 0.165)),
            "small": (k2, k3, sheen), "under": (k1, (0.06, 0.06, 0.07), k2), "edge": (0.125, 0.14, 0.2)}
    bird_wings(m, (0.05, 0.245, 0.04), 0.63, 0.25, look, ((0.08, 0.222, 0.12), (0.022, 0.182, -0.3), 0.011, 0.056))
    for s in (-1, 1):
        nm = m.part("LegF" + ("L" if s < 0 else "R"), (s * 0.036, 0.15, 0.0))
        m.fill(m.tube([(s * 0.036, 0.145, 0.0), (s * 0.036, 0.08, -0.012)], [0.03, 0.014]), f(np.zeros(m.shape)), nm)
        m.fill(m.tube([(s * 0.036, 0.08, -0.012), (s * 0.036, 0.012, 0.0)], [0.009, 0.008]), DARK, nm)
        for a in (-0.5, 0.0, 0.5):
            m.fill(m.tube([(s * 0.036, 0.006, 0.0), (s * 0.036 + a * 0.05, 0.004, 0.05)], [0.007, 0.006]) & (m.Y >= 0), DARK, nm)
        m.fill(m.tube([(s * 0.036, 0.006, 0.0), (s * 0.036, 0.004, -0.032)], [0.007, 0.006]) & (m.Y >= 0), DARK, nm)
    return m


def white_tailed_eagle():
    v = 0.0185
    m = Sculpt("white_tailed_eagle", v, (-1.14, -0.02, -0.52), (1.14, 0.76, 0.5), 43)
    b1, b2, b3 = (0.2, 0.145, 0.1), (0.3, 0.225, 0.155), (0.42, 0.33, 0.235)
    h1, h2, h3 = (0.53, 0.45, 0.33), (0.64, 0.56, 0.43), (0.74, 0.67, 0.54)
    yellow = (0.88, 0.68, 0.16)
    f = coat(m, b1, b2, b3, size=0.05)
    body, up = m.loft([(0.2, 0.07, 0.52, 0.36), (0.13, 0.12, 0.52, 0.24), (0.02, 0.142, 0.485, 0.165), (-0.1, 0.13, 0.425, 0.16), (-0.21, 0.08, 0.35, 0.19), (-0.29, 0.048, 0.305, 0.215)], 2.1)
    m.fill(body, f(up))
    m.part("Head", (0, 0.47, 0.17))
    # The pale head and neck run down into the brown breast.
    hd, hu = m.loft([(0.1, 0.095, 0.53, 0.32), (0.17, 0.088, 0.585, 0.38), (0.23, 0.076, 0.615, 0.44), (0.29, 0.062, 0.615, 0.48), (0.33, 0.04, 0.595, 0.495)], 2.1)
    hc = m.mix(m.blotch(0.04, 4) * 0.5 + m.grain(4) * 0.5, [(0.36, h1), (0.66, h2), (9, h3)])
    low = m.Z + (m.grain(7) - 0.5) * 0.07 + (m.Y - 0.47) * 0.4 < 0.13
    hc[low] = f(hu)[low]
    m.fill(hd, hc, "Head")
    m.paint(body & (m.Z > 0.13) & (m.Y > 0.4) & (m.grain(9) > 0.45), h1)
    # A deep yellow bill with a hook.
    bill, _ = m.loft([(0.31, 0.033, 0.587, 0.508), (0.35, 0.029, 0.588, 0.51), (0.385, 0.02, 0.572, 0.505), (0.41, 0.012, 0.548, 0.487)], 2.0)
    m.fill(bill & ~((m.Z > 0.365) & (m.Z < 0.392) & (m.Y < 0.512)), yellow, "Head")
    m.paint(bill & (np.abs(m.Y - 0.535) < v * 0.5) & (m.Z < 0.375), (0.6, 0.42, 0.1), "Head")
    eye(m, 0.05, 0.572, 0.292, 0.012, "Head", ring=(0.92, 0.78, 0.3))
    m.paint((np.abs(m.Y - 0.598) < v * 0.55) & (m.Z > 0.265) & (m.Z < 0.32) & (np.abs(m.X) > 0.03), b2, "Head")   # a stern brow
    m.part("Tail", (0, 0.27, -0.22))
    # Short, wedge-shaped and white.
    t = (np.abs(m.Y - (0.27 + (m.Z + 0.22) * 0.18)) <= v * 0.95) & (m.Z < -0.19) & (m.Z > -0.49 + np.abs(m.X) * 0.7) & (np.abs(m.X) < 0.06 - (m.Z + 0.19) * 0.3)
    tc = m.mix((np.floor(np.abs(m.X) / v + 0.5).astype(int) % 2) * 0.5 + m.grain(3) * 0.3, [(0.5, (0.95, 0.94, 0.9)), (9, (0.85, 0.83, 0.77))])
    tc[m.Z > -0.26] = m.col(b2)
    m.fill(t, tc, "Tail")

    look = {"flight": ((0.115, 0.085, 0.065), (0.16, 0.12, 0.09), (0.235, 0.18, 0.13)), "covert": (b1, b2, (0.36, 0.275, 0.19)),
            "small": (b2, b3, (0.5, 0.4, 0.29)), "under": ((0.17, 0.125, 0.09), b1, b2), "edge": (0.5, 0.4, 0.28)}
    bird_wings(m, (0.09, 0.44, 0.04), 1.1, 0.56, look, ((0.138, 0.385, 0.17), (0.036, 0.29, -0.37), 0.019, 0.112))
    for s in (-1, 1):
        nm = m.part("LegF" + ("L" if s < 0 else "R"), (s * 0.065, 0.24, 0.0))
        m.fill(m.tube([(s * 0.065, 0.24, 0.0), (s * 0.068, 0.1, -0.01)], [0.068, 0.036]), f(np.zeros(m.shape)), nm)
        m.fill(m.tube([(s * 0.068, 0.1, -0.01), (s * 0.068, 0.02, 0.0)], [0.02, 0.018]), yellow, nm)
        for a, l in ((-0.55, 0.075), (0.0, 0.09), (0.55, 0.075), (0.0, -0.06)):
            m.fill(m.tube([(s * 0.068, 0.012, 0.0), (s * 0.068 + a * 0.08, 0.008, l)], [0.015, 0.013]) & (m.Y >= 0), yellow, nm)
            m.fill(m.ball((s * 0.068 + a * 0.088, 0.008, l * 1.16), (0.014, 0.014, 0.016)) & (m.Y >= 0), DARK, nm)
    return m


# --- adder ------------------------------------------------------------------

def adder():
    v = 0.006
    m = Sculpt("adder", v, (-0.1, -0.01, -0.36), (0.1, 0.07, 0.34), 47)
    base, pale, zig = (0.56, 0.54, 0.47), (0.66, 0.64, 0.57), (0.09, 0.08, 0.08)

    def mid(z):
        return 0.05 * np.sin(z * 17.0) * np.clip((0.3 - z) * 6, 0, 1)

    def snake(z0, z1, part):
        z = m.Z
        g = np.clip((z + 0.345) / 0.2, 0, 1)
        r = 0.0225 * np.clip(g, 0.2, 1) * (1 - 0.3 * np.clip((z - 0.14) / 0.1, 0, 1))
        # Slanting across the body so a bend keeps its width.
        side = (m.X - mid(z)) / np.sqrt(1 + (0.05 * 17 * np.cos(z * 17.0)) ** 2)
        body = (side / r) ** 2 + ((m.Y - r * 0.85) / (r * 0.95)) ** 2 <= 1
        c = m.mix(m.grain(1), [(0.75, base), (9, pale)])
        # The dark zigzag down the back, and a row of blotches on each flank.
        zz = 0.0095 * (2 * np.abs(((z / 0.052) % 1.0) * 2 - 1) - 1)
        c[(np.abs(side - zz) < 0.0072) & (m.Y > r * 0.9)] = m.col(zig)
        c[(np.abs(((z / 0.052 + 0.25) % 1.0) - 0.5) < 0.12) & (np.abs(side) > r * 0.8) & (m.Y < r * 1.2)] = m.col((0.2, 0.18, 0.16))
        c[m.Y < r * 0.25] = m.col((0.24, 0.23, 0.23))
        m.fill(body & (z >= z0) & (z < z1) & (m.Y >= 0), c, part)
    snake(-0.12, 0.215, "Body")
    m.part("Tail", (float(mid(np.array(-0.1))), 0.015, -0.1))
    snake(-0.345, -0.1, "Tail")
    m.part("Head", (float(mid(np.array(0.2))), 0.016, 0.2))
    snake(0.19, 0.26, "Head")
    # A flat arrow-shaped head wider than the neck, a dark V and a red eye.
    hx = mid(0.27 + 0 * m.Z)
    hd, hu = m.loft([(0.235, 0.014, 0.034, 0.004), (0.262, 0.0275, 0.04, 0.004), (0.285, 0.025, 0.041, 0.004), (0.31, 0.017, 0.035, 0.005), (0.324, 0.01, 0.028, 0.008)], 2.2)
    m.fill(hd, m.mix(m.grain(2), [(0.6, base), (9, pale)]), "Head")
    m.paint((np.abs(np.abs(m.X) - (0.29 - m.Z) * 0.55) < v * 0.6) & (m.Z < 0.295) & (m.Y > 0.028), zig, "Head")
    m.paint((np.abs(m.Y - 0.018) < v * 0.5) & (np.abs(m.X) > 0.012) & (m.Z < 0.29), zig, "Head")
    skin = hd & (np.abs(m.Z - 0.297) < v * 0.6) & (np.abs(m.Y - 0.027) < v * 0.6) & (np.abs(m.X) > 0.012)
    m.fill(skin, (0.72, 0.16, 0.08), "Head")
    return m


# --- four-footed ------------------------------------------------------------

def wolverine():
    v = 0.0175
    m = Sculpt("wolverine", v, (-0.22, -0.02, -0.62), (0.22, 0.5, 0.52), 53)
    d, b, l, band = (0.13, 0.09, 0.07), (0.21, 0.145, 0.105), (0.3, 0.215, 0.155), (0.66, 0.52, 0.35)
    f = coat(m, d, b, l, size=0.05)
    body, up = m.loft([(0.27, 0.085, 0.37, 0.18), (0.18, 0.115, 0.4, 0.135), (0.05, 0.128, 0.425, 0.13), (-0.1, 0.138, 0.435, 0.135), (-0.21, 0.13, 0.41, 0.15), (-0.29, 0.085, 0.35, 0.19), (-0.32, 0.045, 0.3, 0.22)], 2.2)
    m.fill(body, f(up))
    # The pale band sweeps from the shoulder along the flank over the rump.
    line = 0.27 + 0.1 * np.clip((-m.Z - 0.05) / 0.25, -0.6, 1) + (m.grain(4) - 0.5) * 0.03
    m.paint((np.abs(m.Y - line) < 0.036) & (m.Z < 0.15), m.mix(m.grain(5), [(0.45, band), (9, (0.55, 0.41, 0.27))]))
    m.paint((m.Y < 0.18) & (m.grain(6) > 0.55), d)
    m.part("Tail", (0, 0.31, -0.29))
    t, tu = m.loft([(-0.25, 0.045, 0.355, 0.255), (-0.34, 0.07, 0.35, 0.2), (-0.44, 0.08, 0.32, 0.14), (-0.54, 0.055, 0.265, 0.12), (-0.59, 0.02, 0.215, 0.135)], 2.0)
    tc = f(tu)
    tc[(m.Z > -0.36) & (m.Y > 0.29) & (m.grain(7) > 0.35)] = m.col(band)
    m.fill(t & ((m.grain(8) > 0.2) | (m.Z > -0.5)), tc, "Tail")
    m.part("Head", (0, 0.29, 0.25))
    hd, hu = m.loft([(0.2, 0.08, 0.375, 0.2), (0.28, 0.098, 0.385, 0.205), (0.34, 0.09, 0.375, 0.215), (0.39, 0.06, 0.335, 0.22), (0.44, 0.042, 0.3, 0.225), (0.465, 0.024, 0.285, 0.24)], 2.2)
    m.fill(hd, f(hu), "Head")
    # A pale mask across the brow, a dark muzzle, small round ears.
    m.paint((m.Y > 0.305) & (m.Z > 0.305) & (m.Z < 0.38) & (np.abs(m.X) > 0.018), m.mix(m.grain(5), [(0.55, (0.52, 0.42, 0.31)), (9, l)]), "Head")
    m.paint(m.Z > 0.39, d, "Head")
    m.paint((m.Z > 0.45) & (m.Y > 0.262) & (np.abs(m.X) < 0.022), (0.03, 0.03, 0.03), "Head")
    for s in (-1, 1):
        m.fill(m.ball((s * 0.076, 0.385, 0.285), (0.03, 0.03, 0.018)), l, "Head")
        m.paint(m.ball((s * 0.076, 0.383, 0.298), (0.016, 0.016, 0.012)), d, "Head")
    m.paint(m.ball((0, 0.2, 0.26), (0.045, 0.035, 0.05)), band, ("Body", "Head"))
    eye(m, 0.045, 0.318, 0.375, 0.009, "Head", glint=False)
    legs4(m, 0.088, 0.17, -0.2, 0.2, 0.23, [0.062, 0.05, 0.042], [0.075, 0.05, 0.043], m.mix(m.grain(9), [(0.6, d), (9, b)]), d, 0.075, (0.72, 0.66, 0.54))
    return m


def pine_marten():
    v = 0.0115
    m = Sculpt("pine_marten", v, (-0.11, -0.02, -0.46), (0.11, 0.34, 0.36), 59)
    d, b, l, bib = (0.3, 0.185, 0.11), (0.41, 0.265, 0.16), (0.52, 0.355, 0.23), (0.9, 0.78, 0.48)
    f = coat(m, d, b, l, size=0.03)
    body, up = m.loft([(0.19, 0.036, 0.235, 0.13), (0.12, 0.052, 0.228, 0.1), (0.02, 0.052, 0.225, 0.105), (-0.07, 0.053, 0.24, 0.112), (-0.14, 0.055, 0.238, 0.115), (-0.19, 0.036, 0.21, 0.135)], 2.1)
    m.fill(body, f(up))
    m.part("Tail", (0, 0.19, -0.17))
    t, tu = m.loft([(-0.15, 0.022, 0.21, 0.16), (-0.23, 0.036, 0.215, 0.14), (-0.33, 0.045, 0.205, 0.115), (-0.4, 0.036, 0.18, 0.11), (-0.44, 0.014, 0.155, 0.125)], 2.0)
    m.fill(t, m.mix(m.grain(4) * 0.5 + (m.Z + 0.44) * 1.4, [(0.42, d), (0.72, b), (9, l)]), "Tail")
    m.part("Head", (0, 0.2, 0.17))
    hd, hu = m.loft([(0.13, 0.036, 0.235, 0.14), (0.19, 0.042, 0.258, 0.165), (0.235, 0.047, 0.266, 0.178), (0.27, 0.034, 0.248, 0.182), (0.3, 0.023, 0.222, 0.184), (0.32, 0.013, 0.21, 0.19)], 2.1)
    m.fill(hd, f(hu), "Head")
    # The creamy yellow bib from chin to chest, big rounded pale-edged ears.
    edge = (m.grain(6) - 0.5) * 0.02
    m.paint((m.Y < 0.196 + edge) & (m.Z > 0.125), m.mix(m.grain(7), [(0.7, bib), (9, (0.82, 0.66, 0.36))]), ("Body", "Head"))
    m.paint((m.Y < 0.196) & (m.Z > 0.2) & (m.Z < 0.3), bib, "Head")
    for s in (-1, 1):
        m.fill(m.ball((s * 0.036, 0.272, 0.215), (0.0215, 0.025, 0.0125)), (0.86, 0.76, 0.56), "Head")
        m.paint(m.ball((s * 0.036, 0.268, 0.226), (0.0135, 0.0165, 0.01)), d, "Head")
    m.paint((m.Z > 0.309) & (m.Y > 0.2), DARK, "Head")
    eye(m, 0.022, 0.226, 0.276, 0.0075, "Head", glint=False)
    legs4(m, 0.037, 0.12, -0.13, 0.135, 0.155, [0.027, 0.02, 0.017], [0.035, 0.021, 0.017], m.mix(m.grain(9), [(0.6, d), (9, b)]), (0.17, 0.11, 0.08), 0.04)
    return m


def hare(name, cols, belly, ear_tip, seed):
    v = 0.0115
    m = Sculpt(name, v, (-0.13, -0.02, -0.3), (0.13, 0.5, 0.32), seed)
    f = coat(m, *cols, belly=belly, size=0.03, below=-0.45)
    body, up = m.loft([(0.17, 0.045, 0.245, 0.13), (0.1, 0.07, 0.25, 0.09), (0.0, 0.082, 0.262, 0.075), (-0.1, 0.092, 0.27, 0.06), (-0.17, 0.078, 0.235, 0.06), (-0.215, 0.04, 0.18, 0.09)], 2.1)
    m.fill(body, f(up))
    m.part("Tail", (0, 0.14, -0.2))
    m.fill(m.ball((0, 0.145, -0.225), (0.034, 0.034, 0.034)), (0.95, 0.94, 0.92), "Tail")   # all white, unlike the brown hare's
    m.part("Head", (0, 0.245, 0.14))
    hd, hu = m.loft([(0.1, 0.04, 0.285, 0.17), (0.155, 0.052, 0.325, 0.2), (0.2, 0.053, 0.332, 0.215), (0.24, 0.042, 0.31, 0.22), (0.27, 0.03, 0.282, 0.222), (0.284, 0.018, 0.268, 0.232)], 2.1)
    m.fill(hd, f(hu), "Head")
    m.paint((m.Y < 0.236) & (m.Z > 0.2), belly, "Head")
    m.paint((m.Z > 0.274) & (m.Y > 0.25) & (np.abs(m.X) < 0.013), (0.24, 0.16, 0.15), "Head")
    eye(m, 0.04, 0.29, 0.212, 0.0105, "Head", ring=(0.62, 0.42, 0.2))
    for s in (-1, 1):
        # Ears shorter than the brown hare's, black-tipped all year.
        nm = m.part("Ear" + ("L" if s < 0 else "R"), (s * 0.022, 0.32, 0.16))
        e = m.tube([(s * 0.022, 0.31, 0.16), (s * 0.034, 0.385, 0.142), (s * 0.038, 0.445, 0.128)], [0.014, 0.02, 0.011])
        m.fill(e, f(np.zeros(m.shape)), nm)
        m.paint(e & (m.Z > 0.15 - (m.Y - 0.32) * 0.26) & (np.abs(np.abs(m.X) - 0.032) < 0.009) & (m.Y < 0.42), (0.8, 0.62, 0.55), nm)
        m.paint(m.Y > 0.428, ear_tip, nm)
    foot = m.mix(m.grain(9), [(0.6, belly), (9, cols[2])])
    legs4(m, 0.045, 0.12, -0.115, 0.13, 0.15, [0.028, 0.019, 0.017], [0.058, 0.034, 0.021], f(np.zeros(m.shape)), foot, 0.04, bend=0.05)
    for s in ("L", "R"):    # long hind feet
        x = 0.045 if s == "R" else -0.045
        m.fill((np.abs(m.X - x) < 0.025) & (m.Z > -0.14) & (m.Z < -0.005) & (m.Y >= 0) & (m.Y < 0.026), foot, "LegH" + s)
    return m


def mountain_hare():
    return hare("mountain_hare", ((0.36, 0.3, 0.24), (0.49, 0.41, 0.32), (0.6, 0.53, 0.44)), (0.82, 0.79, 0.74), DARK, 61)


def mountain_hare_white():
    return hare("mountain_hare_white", ((0.85, 0.85, 0.86), (0.93, 0.93, 0.93), (0.98, 0.98, 0.97)), (0.98, 0.98, 0.97), DARK, 61)


def red_squirrel():
    v = 0.0072
    m = Sculpt("red_squirrel", v, (-0.06, -0.01, -0.2), (0.06, 0.25, 0.16), 67)
    d, b, l, white = (0.5, 0.2, 0.08), (0.66, 0.29, 0.12), (0.78, 0.4, 0.19), (0.95, 0.91, 0.84)
    f = coat(m, d, b, l, belly=white, size=0.02, below=-0.35)
    body, up = m.loft([(0.075, 0.018, 0.118, 0.06), (0.04, 0.03, 0.12, 0.036), (-0.01, 0.036, 0.122, 0.024), (-0.05, 0.036, 0.108, 0.02), (-0.08, 0.02, 0.08, 0.026)], 2.1)
    m.fill(body, f(up))
    m.part("Head", (0, 0.1, 0.06))
    hd, hu = m.loft([(0.05, 0.02, 0.122, 0.066), (0.078, 0.028, 0.138, 0.075), (0.1, 0.027, 0.136, 0.08), (0.122, 0.018, 0.118, 0.084), (0.138, 0.009, 0.104, 0.09)], 2.1)
    m.fill(hd, f(hu), "Head")
    m.paint((m.Z > 0.13) & (m.Y > 0.094), (0.25, 0.13, 0.1), "Head")
    eye(m, 0.018, 0.113, 0.1, 0.0062, "Head", ring=(0.88, 0.74, 0.56))
    for s in (-1, 1):       # tall tufted ears
        nm = "Ear" + ("L" if s < 0 else "R")
        m.part(nm, (s * 0.017, 0.132, 0.08))
        m.fill(m.tube([(s * 0.017, 0.13, 0.08), (s * 0.02, 0.15, 0.078)], [0.0105, 0.0085]), d, nm)
        m.fill(m.tube([(s * 0.02, 0.15, 0.078), (s * 0.022, 0.167, 0.074)], [0.0072, 0.0045]), (0.4, 0.14, 0.05), nm)
    m.part("Tail", (0, 0.06, -0.07))
    # The brush: up behind the back, curling away at its tip.
    pts = [(0, 0.055, -0.068), (0, 0.07, -0.105), (0, 0.125, -0.115), (0, 0.18, -0.105), (0, 0.215, -0.125), (0, 0.21, -0.155)]
    t = m.tube(pts, [0.013, 0.022, 0.03, 0.032, 0.026, 0.01])
    m.fill(t & ((m.grain(5) > 0.12) | (np.abs(m.X) < 0.018)), m.mix(m.grain(6) * 0.6 + np.abs(m.X) * 9, [(0.34, d), (0.6, b), (9, l)]), "Tail")
    legs4(m, 0.024, 0.045, -0.045, 0.06, 0.06, [0.013, 0.0095, 0.008], [0.026, 0.014, 0.01], f(np.zeros(m.shape)), b, 0.022, bend=0.012)
    return m


def pond_turtle():
    """The European pond turtle, lying low as it basks: a smooth shell, a
    moderately flattened oval widest behind the middle, its lip flaring over
    the legs; five broad six-sided plates down the back, four on each side and
    twelve round each half of the rim, fine yellow rays fanning over them;
    neck out and head up, dark skin peppered yellow, legs spread flat."""
    v = 0.0031
    m = Sculpt("pond_turtle", v, (-0.115, -0.003, -0.175), (0.115, 0.088, 0.175), 71)
    shell = [(0.19, 0.155, 0.09), (0.225, 0.183, 0.104), (0.265, 0.215, 0.12)]
    seam, ray, dim = (0.05, 0.042, 0.03), (0.72, 0.58, 0.2), (0.5, 0.41, 0.17)
    skin, skin2, dot = (0.125, 0.118, 0.088), (0.175, 0.162, 0.115), (0.74, 0.62, 0.24)
    ax = np.abs(m.X)
    ln, zz = 0.094, m.Z + 0.004
    half = 0.069 + 0.0085 * np.clip(-zz / 0.06, -1, 1)          # broader behind
    q = ((ax / half) ** 2.15 + np.abs(zz / ln) ** 2.15) ** (1 / 2.15)
    ang = np.arctan2(ax / 0.07, zz / ln) / np.pi * 12            # which rim plate, 0 to 12

    # The plates. Down the back they bulge to six-sided; the side plates
    # meet between them.
    step = 0.0345
    row = (zz + 2.5 * step) / step
    vert = np.clip(np.floor(row), 0, 4)
    side = np.clip(np.floor(row - 0.5), 0, 3)
    hexw = 0.0195 + 0.0085 * (1 - np.abs((row % 1.0) * 2 - 1))
    mid = ax < hexw
    rim = q > 0.84
    plate = np.where(rim, 20 + np.floor(ang), np.where(mid, vert, 8 + side))
    edge = np.where(rim, np.abs(ang - np.round(ang)) * 0.0215 < v * 0.5,
                    np.where(mid, (np.abs(row - np.round(row)) * step < v * 0.5) & (row > 0.5) & (row < 4.5),
                             (np.abs(row - 0.5 - np.round(row - 0.5)) * step < v * 0.5) & (row > 1.0) & (row < 4.0)))
    edge |= (np.abs(ax - hexw) < v * 0.6) & ~rim
    edge |= np.abs(q - 0.84) * 0.075 < v * 0.55

    # A low even dome, flattening into the lip; the seams lie a cell deep.
    under = 0.0125
    dome = 0.0225 + 0.0385 * np.clip(1 - (q / 0.87) ** 2.1, 0, 1) ** 0.74
    lip = 0.022 - 0.006 * np.clip((q - 0.84) / 0.24, 0, 1)
    top = np.where(q < 0.86, dome, lip) - np.where(edge & (q < 0.86), v, 0)
    m.fill((q <= 1.0) & (m.Y <= top) & (m.Y >= 0.017), shell[1])
    m.fill((q > 0.84) & (q <= 1.08) & (m.Y <= lip) & (m.Y >= lip - v * 2.1), shell[1])

    tone = m.mix((np.sin(plate * 12.9898) * 43758.5453) % 1.0 * 0.45 + m.blotch(0.012, 3) * 0.55, [(0.36, shell[0]), (0.66, shell[1]), (9, shell[2])])
    # Rays run out from the middle of each plate toward its seams, one cell
    # wide, broken into dashes that dim outward.
    cz = np.where(mid, (vert - 2.0) * step, (side - 1.5) * step) - 0.004 - 0.003
    cx = np.where(mid, 0.0, 0.0445)
    dx, dz = (ax - cx) * np.where(mid, 0.8, 1.0), m.Z - cz
    far = np.hypot(dx, dz)
    turn = np.arctan2(dx, dz) / (2 * np.pi) * 10 + 0.5
    spoke = np.round(turn)
    on = np.abs(turn - spoke) * np.pi / 5 * far < v * 0.42
    dash = (np.floor(far / v) + np.floor((np.sin(spoke * 7.3 + plate * 3.1) * 4375.85) % 1.0 * 5)) % 5 < 2.5
    rays = on & dash & (far > 0.0048) & (far < 0.0175) & ~rim & ~edge
    tone[rays] = m.col(dim)
    tone[rays & (far < 0.0125)] = m.col(ray)
    mark = rim & (np.abs(ang % 1.0 - 0.5) * 0.0215 < v * 0.55) & ~edge
    tone[mark] = m.col(dim)
    tone[mark & (q > 0.95)] = m.col(ray)
    tone[edge] = m.col(seam)
    m.paint(m.Y >= 0.012, tone, "Body")
    # The flat underside: yellow, darker along its plates.
    belly = (np.abs(zz) % 0.03 < v) | (ax < v * 0.8)
    m.fill((q <= 0.86) & (m.Y < 0.0185) & (m.Y >= under - 0.005), m.mix(m.blotch(0.018, 4) + belly * 0.5, [(0.58, (0.6, 0.48, 0.2)), (9, (0.17, 0.14, 0.085))]), "Body")

    def scaly(mask, part, dots=0.93, seed=5):
        m.fill(mask & (m.Y >= 0), m.mix(m.grain(seed), [(0.5, skin), (dots, skin2), (9, dot)]), part)

    m.part("Head", (0, 0.02, 0.078))
    neck = m.tube([(0, 0.0195, 0.066), (0, 0.025, 0.094), (0, 0.034, 0.116)], [0.0135, 0.0118, 0.0105])
    scaly(neck, "Head", 0.95)
    # Yellow threads along the neck.
    m.paint(neck & (np.abs(np.abs(np.arctan2(m.X, m.Y - 0.028)) - 1.1) < 0.13) & (m.Z % 0.0155 < 0.0095), dim, "Head")
    hd, _ = m.loft([(0.108, 0.0095, 0.045, 0.027), (0.116, 0.0142, 0.0495, 0.0265), (0.126, 0.0148, 0.0505, 0.0275), (0.136, 0.012, 0.0485, 0.029),
                    (0.144, 0.0082, 0.0455, 0.0305), (0.1505, 0.0042, 0.042, 0.033)], 2.4)
    scaly(hd, "Head", 0.86, 6)
    jaw = hd & (m.Y < 0.0325)
    m.paint(jaw, (0.52, 0.44, 0.2), "Head")
    m.paint(hd & (np.abs(m.Y - 0.0345) < v * 0.55) & (m.Z > 0.121), (0.03, 0.028, 0.022), "Head")   # the mouth
    for s in (-1, 1):
        ey = m.ball((s * 0.0108, 0.0425, 0.1345), (0.0042, 0.0042, 0.0046))
        m.fill(ey, (0.82, 0.62, 0.13), "Head")
        m.fill(m.ball((s * 0.0148, 0.0425, 0.135), (0.0026, 0.0021, 0.0021)), (0.012, 0.012, 0.012), "Head")
        m.paint(hd & m.ball((s * 0.003, 0.0405, 0.1495), (0.0018, 0.0018, 0.003)), (0.02, 0.02, 0.02), "Head")   # nostrils

    m.part("Tail", (0, 0.016, -0.09))
    scaly(m.tube([(0, 0.016, -0.08), (0.002, 0.0115, -0.108), (0.007, 0.006, -0.138), (0.015, 0.004, -0.165)], [0.0085, 0.0062, 0.004, 0.0022]), "Tail", 0.93)

    # Legs out to the sides, elbow and knee bent, the soles flat.
    for nm0, z, reach, toes in (("LegF", 0.052, 0.03, 5), ("LegH", -0.054, -0.03, 4)):
        for s in (-1, 1):
            nm = m.part(nm0 + ("L" if s < 0 else "R"), (s * 0.05, 0.016, z))
            sg = np.sign(reach)
            foot = (0.083, z + reach)
            scaly(m.tube([(s * 0.044, 0.0115, z), (s * 0.073, 0.0135, z + reach * 0.2), (s * foot[0], 0.0068, foot[1])], [0.0085, 0.0105, 0.0076]), nm, 0.94, 7)
            # The foot turned a little out, broad and webbed, claws at its front.
            turn_ = np.radians(32 if sg > 0 else 48)
            fx, fz = m.X * s - foot[0], (m.Z - foot[1]) * sg
            out, across = fz * np.cos(turn_) + fx * np.sin(turn_), fx * np.cos(turn_) - fz * np.sin(turn_)
            lnf = 0.0175 if sg > 0 else 0.021
            fan = np.clip((out + 0.006) / (lnf + 0.006), 0, 1)
            wide = 0.0068 + 0.0068 * fan
            toe = np.abs(((across / (2 * wide) + 0.5) * toes) % 1.0 - 0.5) < 0.31
            in_foot = (out > -0.006) & (np.abs(across) < wide) & (m.Y >= 0)
            m.fill(in_foot & (out < lnf - 0.0035) & (m.Y < v), skin, nm)                       # the web
            scaly(in_foot & toe & (out < lnf) & (m.Y < v * (3.2 - 1.6 * fan)), nm, 0.95, 8)     # the toes over it
            m.fill(in_foot & toe & (out >= lnf) & (out < lnf + 0.0068) & (m.Y < v), (0.5, 0.44, 0.3), nm)
    return m


ALL = [raven, white_tailed_eagle, adder, wolverine, pine_marten, mountain_hare, mountain_hare_white, red_squirrel, pond_turtle]


def main():
    want = sys.argv[1:]
    shapes = {}
    for f in ALL:
        if want and f.__name__ not in want:
            continue
        s = f().export()
        shapes[f.__name__] = s
        near = sum(len(p["quads"]) for p in s["parts"].values())
        print("%-22s %5d rectangles in %2d parts, %4d far, %2d colours" % (f.__name__, near, len(s["parts"]), len(s["far"]), len(s["colours"])))
    os.makedirs(os.path.join(ROOT, OUT), exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "shapes.json")
        with open(path, "w") as fh:
            json.dump(shapes, fh, default=float)
        subprocess.run([os.environ.get("GODOT", "godot"), "--headless", "--path", ROOT, "-s", "res://tools/animals/save_sea_models.gd", "--", path, "res://" + OUT], check=True)


if __name__ == "__main__":
    main()
