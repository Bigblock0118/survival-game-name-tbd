#!/usr/bin/env python3
"""The sea's animals as small-voxel models (asked for by Kyle, 2026-12-28).

Each is sculpted from the real animal's proportions and markings with
voxel_sculpt.py, then saved for the game by save_sea_models.gd. Needs numpy
and Godot 4.8 (`godot` on PATH, or GODOT). From the repository root:

    python3 tools/animals/sea_animals_voxel.py            # all of them
    python3 tools/animals/sea_animals_voxel.py cod orca   # just these

Writes assets/models/sea/<species>.scn (drawn by scripts/entities/sea_models.gd).
Sizes are real metres, matching `size` in data/animals.json.
"""
import json
import math
import os
import subprocess
import sys
import tempfile

import numpy as np

from voxel_sculpt import Sculpt, curve

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = "assets/models/sea"
BLACK = (0.04, 0.04, 0.05)
GLINT = (0.5, 0.53, 0.55)


def eye(m, x, y, z, r, part="Body", ring=None, glint=True):
    """A round eye on each side of a head: an iris ring, the pupil, a glint."""
    skin = m.parts[part] > 0
    # Only the outermost cell of the head at each height, on both sides.
    ax = np.abs(m.X)
    out = skin & (ax >= np.where(skin, ax, 0).max(axis=0, keepdims=True) - m.v * 0.5) & (ax > x * 0.35)
    d = np.hypot(m.Y - y, m.Z - z)
    if ring:
        m.fill(skin & out & (d <= r + m.v * 0.9), ring, part)
    m.fill(skin & out & (d <= r), BLACK, part)
    if glint:
        k = np.abs(m.Y - y - r * 0.5) < m.v * 0.51
        m.fill(skin & out & k & (np.abs(m.Z - z - r * 0.5) < m.v * 0.51), GLINT, part)


def split_tail(m, body, colour, z_tail, joint):
    """The body behind z_tail swings as the tail; a slimmer plug of it runs
    `joint` metres forward inside the body, so a bend opens no gap."""
    m.part("Tail", (0, 0, z_tail))
    m.fill(body & (m.Z < z_tail), colour, "Tail")
    m.fill(body & (m.Z >= z_tail), colour)


def rays(m, base, dark, along, every=2):
    """Fin colours in thin rays."""
    return m.mix((np.floor(along / m.v + 0.5).astype(int) % every == 0) * 1.0, [(0.5, base), (9, dark)])


# --- fish -------------------------------------------------------------------

def cod():
    v = 0.0085
    m = Sculpt("cod", v, (-0.12, -0.13, -0.38), (0.12, 0.14, 0.37), 3)
    k = [(0.36, 0.012, 0.004, -0.018), (0.335, 0.03, 0.026, -0.036), (0.28, 0.046, 0.05, -0.058), (0.2, 0.057, 0.07, -0.078),
         (0.1, 0.06, 0.078, -0.088), (0.0, 0.052, 0.068, -0.074), (-0.1, 0.038, 0.05, -0.05), (-0.2, 0.02, 0.03, -0.028), (-0.27, 0.011, 0.024, -0.022)]
    body, up = m.loft(k, 2.1)
    back, mid, side, belly = (0.33, 0.3, 0.17), (0.47, 0.42, 0.25), (0.62, 0.56, 0.38), (0.9, 0.87, 0.78)
    tone = up + (m.blotch(0.03) - 0.5) * 0.9
    skin = m.mix(-tone, [(-0.55, back), (-0.1, mid), (0.42, side), (9, belly)])
    spots = (m.blotch(0.014, 5) > 0.68) & (up > -0.25)
    skin[spots] = m.col((0.28, 0.24, 0.13))
    split_tail(m, body, skin, -0.13, 0.03)
    # The pale lateral line: arched over the breast fin, straight behind.
    line = np.where(m.Z > 0.02, 0.022 + 0.016 * np.clip((m.Z - 0.02) / 0.12, 0, 1), 0.006 + 0.016 * np.clip((m.Z + 0.12) / 0.14, 0, 1))
    m.paint((np.abs(m.Y - line) < v * 0.51) & (m.Z < 0.22), (0.86, 0.83, 0.7), ("Body", "Tail"))
    fin, ray = (0.45, 0.4, 0.25), (0.33, 0.29, 0.17)
    fc = rays(m, fin, ray, m.Z)
    for a, b, h in [(0.17, 0.075, 0.135), (0.055, -0.065, 0.12), (-0.08, -0.175, 0.095)]:
        f, _, _ = m.fin([(a, 0.02), (a - 0.03, h), (a - 0.05, h), (b - 0.012, 0.035), (b, 0.0)])
        m.fill(f & ~body, fc, "Body" if b > -0.13 else "Tail")
    for a, b, h in [(0.03, -0.07, -0.108), (-0.085, -0.175, -0.082)]:
        f, _, _ = m.fin([(a, -0.02), (a - 0.035, h), (a - 0.055, h), (b - 0.01, -0.03), (b, 0.0)])
        m.fill(f & ~body, fc, "Body" if b > -0.13 else "Tail")
    f, _, _ = m.fin([(-0.25, 0.022), (-0.35, 0.068), (-0.365, 0.064), (-0.352, 0.0), (-0.365, -0.064), (-0.35, -0.068), (-0.25, -0.02)])
    m.fill(f, rays(m, fin, ray, m.Y), "Tail")
    for s in (-1, 1):
        f, _, _ = m.plate((s * 0.052, -0.012, 0.19), (s * 0.42, -0.12, -1), (0, 1, 0), [(0, -0.018), (0.06, -0.03), (0.085, -0.01), (0.08, 0.014), (0, 0.014)])
        m.fill(f & ~body, fin)
        f, _, _ = m.plate((s * 0.022, -0.07, 0.215), (s * 0.3, -0.7, -1), (0, 1, 0), [(0, -0.012), (0.05, -0.008), (0.05, 0.006), (0, 0.012)])
        m.fill(f & ~body, side)
    m.paint((np.abs(m.Y + 0.014 - (0.36 - m.Z) * 0.1) < v * 0.51) & (m.Z > 0.31), (0.25, 0.2, 0.14))   # the mouth
    gill = np.abs(m.Z - 0.222 + (m.Y / 0.07) ** 2 * 0.02) < v * 0.51
    m.paint(gill & (np.abs(up) < 0.75), back)
    m.fill(m.tube([(0, -0.045, 0.318), (0, -0.072, 0.312)], [0.004, 0.003]), belly)   # the chin barbel
    eye(m, 0.034, 0.02, 0.293, 0.0125, ring=(0.8, 0.72, 0.45))
    return m


def herring():
    v = 0.005
    m = Sculpt("herring", v, (-0.05, -0.05, -0.15), (0.05, 0.055, 0.15), 5)
    k = [(0.14, 0.004, 0.0, -0.008), (0.125, 0.009, 0.01, -0.016), (0.1, 0.014, 0.02, -0.024), (0.05, 0.018, 0.028, -0.032),
         (0.0, 0.018, 0.028, -0.032), (-0.05, 0.013, 0.02, -0.022), (-0.09, 0.006, 0.01, -0.011), (-0.105, 0.004, 0.009, -0.01)]
    body, up = m.loft(k, 2.0)
    g = (m.grain() - 0.5) * 0.25
    skin = m.mix(-(up + g), [(-0.62, (0.13, 0.27, 0.36)), (-0.32, (0.24, 0.46, 0.5)), (0.1, (0.7, 0.79, 0.82)), (0.6, (0.84, 0.88, 0.9)), (9, (0.95, 0.96, 0.96))])
    split_tail(m, body, skin, -0.045, 0.01)
    fin = (0.42, 0.52, 0.56)
    f, _, _ = m.fin([(0.025, 0.015), (0.012, 0.05), (0.004, 0.05), (-0.022, 0.03), (-0.024, 0.015)])
    m.fill(f & ~body, fin)
    f, _, _ = m.fin([(-0.052, -0.012), (-0.06, -0.028), (-0.09, -0.018), (-0.09, -0.005)])
    m.fill(f & ~body, (0.7, 0.75, 0.77), "Tail")
    f, _, _ = m.fin([(-0.095, 0.008), (-0.138, 0.043), (-0.145, 0.04), (-0.122, 0.0), (-0.145, -0.04), (-0.138, -0.043), (-0.095, -0.008)])
    m.fill(f, fin, "Tail")
    for s in (-1, 1):
        f, _, _ = m.plate((s * 0.012, -0.018, 0.085), (s * 0.5, -0.35, -1), (0, 1, 0), [(0, -0.006), (0.03, -0.005), (0.03, 0.003), (0, 0.005)])
        m.fill(f & ~body, (0.76, 0.8, 0.82))
        f, _, _ = m.plate((s * 0.006, -0.028, 0.0), (s * 0.4, -0.5, -1), (0, 1, 0), [(0, -0.005), (0.018, -0.003), (0.018, 0.003), (0, 0.004)])
        m.fill(f & ~body, (0.76, 0.8, 0.82))
    m.paint((np.abs(m.Z - 0.093 + (m.Y / 0.025) ** 2 * 0.006) < v * 0.51) & (np.abs(up) < 0.8), (0.52, 0.62, 0.66))
    m.paint((m.Z > 0.128) & (np.abs(m.Y + 0.004) < v * 0.51), (0.3, 0.38, 0.42))
    eye(m, 0.011, 0.002, 0.114, 0.0055, ring=(0.9, 0.9, 0.8), glint=False)
    return m


def flounder():
    v = 0.006
    m = Sculpt("flounder", v, (-0.13, -0.03, -0.2), (0.13, 0.04, 0.19), 7)
    w, = curve([(0.165, 0.006), (0.15, 0.024), (0.12, 0.05), (0.06, 0.077), (0.0, 0.083), (-0.06, 0.063), (-0.11, 0.028), (-0.135, 0.017), (-0.15, 0.016)], m.Z)
    lift = 0.013 * np.sqrt(np.clip(1 - (m.X / np.maximum(w, 1e-6)) ** 2, 0, 1)) * np.clip(0.5 + w / 0.09, 0, 1.25)
    inside = (np.abs(m.X) <= w) & (m.Z > -0.15) & (m.Z < 0.166)
    body = inside & (m.Y <= lift + v * 0.5) & (m.Y >= -0.008)
    n = m.blotch(0.022) + (m.grain(2) - 0.5) * 0.25
    base = [(0.3, (0.3, 0.25, 0.15)), (0.46, (0.41, 0.35, 0.22)), (0.66, (0.52, 0.45, 0.3)), (9, (0.62, 0.55, 0.39))]
    skin = m.mix(n, base)
    skin[(m.Y < -0.004) & (m.Y < lift * 0.3)] = m.col((0.9, 0.88, 0.82))
    m.part("Tail", (0, 0, -0.1))
    m.fill(body & (m.Z >= -0.1), skin)
    m.fill(body & (m.Z < -0.1), skin, "Tail")
    # The fin that fringes it all round, in rays, widest amidships.
    zc = np.clip((0.125 - m.Z) / 0.245, 0, 1)
    fr = 0.03 * np.sin(np.pi * zc) ** 0.7
    fringe = ~inside & (np.abs(m.X) <= w + fr) & (m.Z < 0.125) & (m.Z > -0.12) & (np.abs(m.Y + 0.006) < v * 0.51)
    fc = m.mix((np.floor((m.Z + np.abs(m.X) * 0.35) / v).astype(int) % 3 == 0) * 1.0, [(0.5, (0.47, 0.4, 0.26)), (9, (0.31, 0.26, 0.16))])
    m.fill(fringe & (m.Z >= -0.1), fc)
    m.fill(fringe & (m.Z < -0.1), fc, "Tail")
    tail = (np.abs(m.X) <= 0.016 + (-0.14 - m.Z) * 0.62) & (m.Z < -0.14) & (m.Z > -0.19 + np.abs(m.X) * 0.18) & (np.abs(m.Y) < v * 0.51)
    m.fill(tail, m.mix((np.floor(m.X / v + 0.5).astype(int) % 2) * 1.0, [(0.5, (0.47, 0.4, 0.26)), (9, (0.33, 0.28, 0.17))]), "Tail")
    top = m.Y > 0.0
    for x, z in [(0.045, 0.05), (-0.05, 0.02), (0.03, -0.03), (-0.025, 0.075), (0.06, 0.0), (-0.035, -0.05), (0.0, 0.015), (0.012, -0.08)]:
        m.paint(top & (np.hypot(m.X - x, m.Z - z) < 0.0085), (0.82, 0.42, 0.14), ("Body", "Tail"))
    m.paint(top & (np.abs(m.X - 0.004 - 0.018 * np.clip((m.Z - 0.04) / 0.05, 0, 1)) < v * 0.51) & (m.Z < 0.1), (0.3, 0.25, 0.15), ("Body", "Tail"))
    # Both eyes on the upper side, up on their bumps, close beside a twisted mouth.
    for x, z in [(0.02, 0.122), (-0.012, 0.128)]:
        m.fill(m.ball((x, 0.012, z), (0.012, 0.013, 0.012)), (0.52, 0.45, 0.3))
        m.fill(m.ball((x, 0.021, z), (0.007, 0.007, 0.007)), BLACK)
    m.paint((np.abs(m.Z - 0.15 + m.X * 0.3) < v * 0.51) & (m.X < 0.004) & top, (0.22, 0.17, 0.1))
    return m


def common_stingray():
    v = 0.0115
    m = Sculpt("common_stingray", v, (-0.3, -0.05, -0.62), (0.3, 0.07, 0.3), 9)
    w, = curve([(0.265, 0.008), (0.24, 0.05), (0.18, 0.13), (0.1, 0.225), (0.05, 0.262), (0.0, 0.25), (-0.07, 0.185), (-0.13, 0.11), (-0.17, 0.05), (-0.19, 0.03)], m.Z)
    u = np.abs(m.X) / np.maximum(w, 1e-6)
    ends = np.clip((0.275 - m.Z) / 0.1, 0, 1) * np.clip((m.Z + 0.23) / 0.09, 0, 1)
    core = np.exp(-(m.X / 0.085) ** 2) * 0.026 * ends
    mid = 0.03 * np.clip(u, 0, 1) ** 2.2 * np.sin((m.Z + 0.12) * 9.0) * 0.55   # the wings' gentle ripple
    thick = 0.0075 + 0.012 * np.clip(1 - u, 0, 1) * ends
    disc = (u <= 1.0) & (m.Z > -0.19) & (m.Z < 0.266) & (m.Y <= mid + thick + core) & (m.Y >= mid - 0.0085 - core * 0.25)
    n = m.blotch(0.06) * 0.7 + m.grain(1) * 0.3
    skin = m.mix(n, [(0.36, (0.32, 0.28, 0.21)), (0.6, (0.42, 0.37, 0.28)), (9, (0.5, 0.45, 0.35))])
    skin[(m.Y < mid - v * 0.35) & (u < 0.88) & (m.Z < 0.23)] = m.col((0.92, 0.9, 0.86))
    skin[(u > 0.93) & (m.Y >= mid - v * 0.35)] = m.col((0.29, 0.25, 0.19))
    m.fill(disc, skin)
    m.fill(m.ball((0, 0.02, 0.02), (0.06, 0.03, 0.16)) & (m.Y > 0), skin)
    m.part("Tail", (0, 0, -0.16))
    for s in (-1, 1):   # the pelvic fins, behind the disc
        f, _, _ = m.plate((s * 0.03, -0.004, -0.17), (s, 0, -0.55), (0, 0, 1), [(-0.02, 0.03), (0.055, 0.03), (0.06, -0.01), (0.0, -0.05)])
        m.fill(f & ~disc, (0.38, 0.33, 0.25))
        m.fill(m.ball((s * 0.034, 0.045, 0.145), (0.017, 0.016, 0.02)), (0.42, 0.37, 0.28))
        m.fill(m.ball((s * 0.043, 0.05, 0.149), (0.01, 0.009, 0.011)), BLACK)
        m.fill(m.ball((s * 0.036, 0.038, 0.112), (0.012, 0.012, 0.013)), (0.13, 0.11, 0.09))   # the breathing hole behind it
    m.fill(m.tube([(0, 0.008, -0.12), (0, 0.006, -0.3), (0, 0.006, -0.6)], [0.021, 0.013, 0.004]), m.mix(-m.Z, [(0.3, (0.38, 0.33, 0.25)), (9, (0.2, 0.17, 0.14))]), "Tail")
    m.fill(m.tube([(0, 0.02, -0.27), (0, 0.028, -0.37)], [0.006, 0.004]), (0.88, 0.84, 0.72), "Tail")   # its spine
    return m


def conger_eel():
    v = 0.0135
    m = Sculpt("conger_eel", v, (-0.14, -0.09, -0.78), (0.14, 0.1, 0.74), 11)

    def path(z):
        return 0.055 * np.sin(z * 5.2) * np.clip((0.72 - z) / 0.5, 0, 1)
    dx = m.X - path(m.Z)
    r, = curve([(0.72, 0.022), (0.7, 0.034), (0.62, 0.046), (0.5, 0.052), (0.2, 0.052), (-0.2, 0.042), (-0.5, 0.026), (-0.7, 0.01), (-0.76, 0.006)], m.Z)
    h = r * (1.0 + 0.25 * np.clip(-m.Z / 0.6, 0, 1))
    up = m.Y / h
    body = ((dx / r) ** 2 + up ** 2 <= 1.0) & (m.Z <= 0.72) & (m.Z >= -0.765)
    n = up + (m.blotch(0.05) - 0.5) * 0.5
    skin = m.mix(-n, [(-0.45, (0.2, 0.2, 0.2)), (0.15, (0.31, 0.31, 0.3)), (0.55, (0.47, 0.46, 0.43)), (9, (0.8, 0.78, 0.72))])
    m.part("Tail", (path(np.array(-0.02)), 0, -0.02))
    m.fill(body & (m.Z >= -0.02), skin)
    m.fill(body & (m.Z < -0.02), skin, "Tail")
    # One long fin over the back and round the tail, edged with black.
    top = h + 0.028 * np.clip((0.5 - m.Z) / 0.12, 0, 1)
    low = h + 0.024 * np.clip((0.02 - m.Z) / 0.12, 0, 1)
    on = (np.abs(dx) < v * 0.51) & ~body & (m.Z > -0.775)
    for mask, edge in ((on & (m.Y > 0) & (m.Y < top) & (m.Z < 0.5), top - m.Y), (on & (m.Y < 0) & (-m.Y < low) & (m.Z < 0.02), low + m.Y)):
        fc = m.mix(edge, [(v, (0.06, 0.06, 0.07)), (9, (0.4, 0.4, 0.38))])
        m.fill(mask & (m.Z >= -0.02), fc)
        m.fill(mask & (m.Z < -0.02), fc, "Tail")
    for s in (-1, 1):
        o = path(np.array(0.5))
        f, _, _ = m.plate((o + s * 0.046, -0.006, 0.5), (s * 0.45, -0.05, -1), (0, 1, 0), [(0, -0.014), (0.05, -0.026), (0.075, -0.008), (0.06, 0.016), (0, 0.014)])
        m.fill(f & ~body, (0.24, 0.24, 0.24))
    m.paint((np.abs(m.Y + 0.008) < v * 0.51) & (m.Z > 0.62), (0.13, 0.12, 0.12))   # the wide mouth
    m.paint((np.abs(m.Y - 0.006) < v * 0.51) & (m.Z > 0.66), (0.55, 0.53, 0.49))   # its thick pale lip
    hx = path(np.array(0.655))
    for s in (-1, 1):
        d = np.hypot(m.Y - 0.018, m.Z - 0.65)
        side = (m.parts["Body"] > 0) & (s * (m.X - hx) > 0.016)
        m.fill(side & (d < 0.021), (0.72, 0.73, 0.7))
        m.fill(side & (d < 0.012), BLACK)
        m.paint(side & (np.abs(m.Z - 0.535) < v * 0.51) & (np.abs(m.Y + 0.012) < 0.016), (0.1, 0.1, 0.1))   # the gill
    return m


# --- crab, lobster, squid, octopus ------------------------------------------

def edible_crab():
    v = 0.0048
    m = Sculpt("edible_crab", v, (-0.2, -0.055, -0.1), (0.2, 0.055, 0.16), 13)
    red, deep, light, cream = (0.6, 0.31, 0.19), (0.48, 0.23, 0.14), (0.71, 0.42, 0.27), (0.89, 0.79, 0.62)
    # The shell: a broad oval, fuller in front, domed, its rim crimped like a pie.
    zz = m.Z - 0.004
    a = np.arctan2(zz, m.X)
    crimp = np.where(zz > -0.01, 0.0042 * np.cos(a * 22.0), 0.0)
    rx, rz = 0.108, np.where(zz > 0, 0.066, 0.056)
    q = np.hypot(m.X / rx, zz / rz)
    edge = 1.0 + crimp / 0.075
    dome = 0.03 * np.sqrt(np.clip(1 - q ** 2.4, 0, 1)) + 0.004
    shell = (q <= edge) & (m.Y <= dome) & (m.Y >= -0.006 - 0.012 * np.sqrt(np.clip(1 - q ** 2, 0, 1)))
    n = m.blotch(0.016) * 0.65 + m.grain() * 0.35
    skin = m.mix(n, [(0.36, deep), (0.68, red), (9, light)])
    skin[(q > 0.9) & (m.Y > -0.002) & (zz > -0.012)] = m.col((0.76, 0.5, 0.33))
    skin[(q > 0.86) & (m.Y > -0.002) & (zz > -0.012) & (np.cos(a * 22.0) < -0.35)] = m.col(deep)
    skin[m.Y < -0.005] = m.col(cream)
    m.fill(shell, skin)
    # The grooves that mark the shell's middle from its sides.
    groove = (np.abs(np.abs(m.X) - 0.03 - 0.35 * np.abs(m.Z - 0.0)) < v * 0.55) & (np.abs(m.Z) < 0.034) & (m.Y > 0.012)
    m.paint(groove, deep)
    for s in (-1, 1):
        m.fill(m.tube([(s * 0.016, 0.004, 0.066), (s * 0.018, 0.013, 0.073)], [0.004, 0.004]), deep)
        m.fill(m.ball((s * 0.018, 0.016, 0.0745), (0.005, 0.005, 0.005)), BLACK)
        m.fill(m.tube([(s * 0.007, 0.004, 0.07), (s * 0.009, 0.007, 0.087)], [0.002, 0.002]), (0.7, 0.36, 0.22))
    m.fill(m.ball((0, -0.012, 0.055), (0.022, 0.009, 0.014)), cream)   # the mouthparts
    m.part("Tail", (0, -0.016, -0.03))
    m.fill(m.ball((0, -0.0175, -0.02), (0.016, 0.005, 0.03)), (0.8, 0.68, 0.5), "Tail")   # the tail flap, folded under
    leg = m.mix(m.blotch(0.012, 3) * 0.6 + m.grain(3) * 0.4, [(0.42, deep), (9, red)])
    for s in (-1, 1):
        for i in range(4):
            nm = m.part("Leg%d%s" % (i, "L" if s < 0 else "R"), (s * 0.075, -0.008, 0.03 - i * 0.024))
            yaw = 0.55 - i * 0.42
            rch = [0.112, 0.126, 0.12, 0.098][i]
            c, d = math.cos(yaw) * s, math.sin(yaw)
            o = np.array([s * 0.07, -0.008, 0.03 - i * 0.024])
            p = [o + np.array([c * rch * t, y, d * rch * t]) for t, y in ((0.0, 0.0), (0.52, 0.03), (0.82, 0.006), (1.0, -0.036))]
            m.fill(m.tube(p[:3], [0.0075, 0.0068, 0.005], 1.2), leg, nm)
            m.fill(m.tube(p[2:], [0.005, 0.0022]), m.mix(-m.Y, [(0.022, red), (9, (0.13, 0.09, 0.07))]), nm)
            m.fill(m.tube([p[1] + [0, 0.0, 0], p[1] + [c * 0.004, 0.002, 0]], [0.0068, 0.0068]) & (m.Y > 0.026), light, nm)
    m.part("Head", (0, -0.004, 0.05))
    claw = m.mix(m.blotch(0.016, 4) * 0.65 + m.grain(4) * 0.35, [(0.4, deep), (0.72, red), (9, light)])
    for s in (-1, 1):
        big = 1.0 if s > 0 else 0.92
        m.fill(m.tube([(s * 0.07, -0.004, 0.035), (s * 0.108, 0.0, 0.056), (s * 0.103, 0.004, 0.082)], [0.012, 0.014, 0.014]), claw, "Head")
        t = 0.62   # the heavy hand, turned in across the front
        rot = np.array([[math.cos(t), 0, -s * math.sin(t)], [0, 1, 0], [s * math.sin(t), 0, math.cos(t)]])
        hand = m.ball((s * 0.082, 0.004, 0.103), (0.02 * big, 0.022 * big, 0.034 * big), rot)
        hc = claw.copy()
        hc[m.Y < -0.009] = m.col(cream)
        m.fill(hand, hc, "Head")
        for y, b in ((0.012, 0.01), (-0.008, -0.004)):
            f = m.tube([(s * 0.066, y, 0.121), (s * 0.05, y + b * 0.5, 0.139), (s * 0.034, y - b * 0.6, 0.143)], [0.0105 * big, 0.0085, 0.0045])
            m.fill(f, m.mix(np.abs(m.X), [(0.054, (0.07, 0.06, 0.06)), (9, red)]), "Head")
    return m


def lobster():
    v = 0.0065
    m = Sculpt("lobster", v, (-0.15, -0.07, -0.25), (0.15, 0.09, 0.35), 15)
    dark, blue, light, tan = (0.07, 0.1, 0.21), (0.13, 0.2, 0.38), (0.25, 0.35, 0.55), (0.75, 0.6, 0.38)
    n = m.blotch(0.018) * 0.65 + m.grain() * 0.35

    def shellcol(up):
        c = m.mix(n, [(0.4, dark), (0.67, blue), (9, light)])
        c[up + (m.grain(7) - 0.5) * 0.5 < -0.55] = m.col(tan)
        return c
    k = [(0.155, 0.006, 0.02, 0.006), (0.13, 0.02, 0.026, -0.014), (0.1, 0.031, 0.034, -0.026), (0.05, 0.036, 0.038, -0.031), (0.0, 0.034, 0.036, -0.03), (-0.02, 0.031, 0.031, -0.028)]
    body, up = m.loft(k, 2.3)
    m.fill(body, shellcol(up))
    m.paint((np.abs(m.Z - 0.052 - m.Y * 0.35) < v * 0.51) & (up > -0.3), dark)   # the groove across the shell
    m.fill(m.tube([(0, 0.024, 0.14), (0, 0.03, 0.183)], [0.006, 0.003]), blue)   # the beak between its eyes
    for s in (-1, 1):
        m.fill(m.ball((s * 0.017, 0.026, 0.148), (0.0075, 0.0075, 0.0075)), BLACK)
        # Long red feelers swept out and back, short ones in front.
        m.fill(m.tube([(s * 0.013, 0.008, 0.145), (s * 0.05, 0.03, 0.225), (s * 0.095, 0.052, 0.2), (s * 0.128, 0.062, 0.06), (s * 0.135, 0.05, -0.1)], [0.004] * 5), (0.72, 0.24, 0.12))
        m.fill(m.tube([(s * 0.007, 0.012, 0.15), (s * 0.02, 0.026, 0.205)], [0.003, 0.003]), (0.72, 0.24, 0.12))
    # The tail: six overlapping rings and a fan, sagging a little.
    m.part("Tail", (0, 0, -0.02))
    zt = np.clip((-0.01 - m.Z) / 0.165, 0, 1)
    seg = (zt * 6.0) % 1.0
    r = (0.032 - 0.011 * zt) * (0.93 + 0.12 * seg)
    yc = 0.002 - 0.014 * zt ** 1.5
    tup = (m.Y - yc) / r
    ring = ((m.X / r) ** 2 + tup ** 2 <= 1) & (m.Z <= -0.008) & (m.Z >= -0.176)
    ring |= (np.abs(np.abs(m.X) - r * 0.93) < v * 0.6) & (seg > 0.35) & (m.Y < yc) & (m.Y > yc - r * 1.05) & (m.Z <= -0.02) & (m.Z >= -0.17)   # side plates
    tc = shellcol(tup)
    tc[(seg > 0.8) & (tup > -0.4)] = m.col(light)
    tc[(seg < 0.14) & (tup > -0.4)] = m.col(dark)
    m.fill(ring, tc, "Tail")
    fan = np.zeros(m.shape, bool)
    for ang in (-0.95, -0.48, 0.0, 0.48, 0.95):
        c, sn = math.sin(ang), -math.cos(ang)
        du, dw = m.X * c + (m.Z + 0.165) * sn, m.X * -sn + (m.Z + 0.165) * c
        lobe = ((du - 0.034) / 0.034) ** 2 + (dw / 0.0165) ** 2 <= 1
        lobe &= np.abs(m.Y + 0.013 + 0.003 * abs(ang)) < v * 0.75
        m.fill(lobe, m.mix(-du, [(-0.062, (0.62, 0.36, 0.2)), (9, blue if abs(ang) == 0.48 else dark)]), "Tail")
        fan |= lobe
    for s in (-1, 1):
        for i in range(4):
            nm = m.part("Leg%d%s" % (i, "L" if s < 0 else "R"), (s * 0.028, -0.018, 0.085 - i * 0.027))
            o = np.array([s * 0.024, -0.016, 0.085 - i * 0.027])
            dz = 0.03 - i * 0.022
            m.fill(m.tube([o, o + [s * 0.034, 0.014, dz * 0.5], o + [s * 0.064, -0.012, dz], o + [s * 0.074, -0.032, dz * 1.15]], [0.0055, 0.005, 0.004, 0.003]), m.mix(np.abs(m.X), [(0.062, blue), (0.08, (0.55, 0.24, 0.14)), (9, tan)]), nm)
    m.part("Head", (0, -0.005, 0.12))
    for s in (-1, 1):
        big = 1.16 if s > 0 else 0.9   # the heavy crusher and the slimmer cutter
        m.fill(m.tube([(s * 0.02, -0.012, 0.115), (s * 0.055, -0.006, 0.145), (s * 0.062, 0.0, 0.185)], [0.0095, 0.012, 0.0135]), m.mix(n, [(0.45, dark), (9, blue)]), "Head")
        t = 0.12
        rot = np.array([[math.cos(t), 0, -s * math.sin(t)], [0, 1, 0], [s * math.sin(t), 0, math.cos(t)]])
        hand = m.ball((s * 0.06, 0.002, 0.226), (0.024 * big, 0.0155 * big, 0.042), rot)
        hc = m.mix(n, [(0.38, dark), (0.66, blue), (9, light)])
        hc[m.Y < -0.009] = m.col(tan)
        m.fill(hand, hc, "Head")
        tip = m.mix(m.Z, [(0.302, blue), (9, (0.78, 0.42, 0.24))])
        m.fill(m.tube([(s * 0.07, 0.002, 0.25), (s * 0.07, 0.002, 0.288), (s * 0.056, 0.002, 0.32)], [0.013 * big, 0.0105 * big, 0.004], 0.8), tip, "Head")
        m.fill(m.tube([(s * 0.044, 0.002, 0.248), (s * 0.036, 0.002, 0.28), (s * 0.043, 0.002, 0.312)], [0.0105 * big, 0.0085 * big, 0.0035], 0.8), tip, "Head")
    return m


def veined_squid():
    v = 0.0068
    m = Sculpt("veined_squid", v, (-0.12, -0.06, -0.32), (0.12, 0.06, 0.3), 17)
    pale, pink, red, white = (0.91, 0.79, 0.73), (0.83, 0.6, 0.54), (0.55, 0.22, 0.18), (0.95, 0.91, 0.88)
    m.part("Tail", (0, 0, 0.03))
    r, = curve([(0.04, 0.033), (0.02, 0.037), (-0.08, 0.039), (-0.17, 0.028), (-0.25, 0.013), (-0.305, 0.004)], m.Z)
    up = m.Y / r
    mantle = ((m.X / r) ** 2 + up ** 2 <= 1) & (m.Z <= 0.04) & (m.Z > -0.31)
    n = m.grain() * 0.55 + m.blotch(0.02) * 0.45 - np.clip(up, -1, 1) * 0.12
    skin = m.mix(n, [(0.2, red), (0.42, pink), (0.76, pale), (9, white)])
    veins = (np.abs(np.sin(m.Z * 75 + np.abs(m.X) * 60)) > 0.88) & (np.abs(up) < 0.5) & (m.Z > -0.14)
    skin[veins] = m.col((0.62, 0.28, 0.22))   # the dark flames along its sides
    m.fill(mantle, skin, "Tail")
    fw, = curve([(-0.09, 0.0), (-0.13, 0.055), (-0.17, 0.088), (-0.22, 0.066), (-0.27, 0.03), (-0.31, 0.006)], m.Z)
    fins = (np.abs(m.X) <= fw) & (m.Z < -0.09) & (m.Z > -0.312) & (np.abs(m.Y - 0.006 - 0.012 * (np.abs(m.X) / 0.088) ** 2) < v * 0.51)
    m.fill(fins & ~mantle, m.mix(m.grain(3), [(0.2, pink), (9, white)]), "Tail")
    head, hup = m.loft([(0.04, 0.026, 0.024, -0.026), (0.07, 0.029, 0.024, -0.026), (0.1, 0.021, 0.019, -0.021), (0.12, 0.018, 0.016, -0.018)], 2.0)
    m.fill(head, skin)
    for s in (-1, 1):
        m.fill(m.ball((s * 0.026, 0.0, 0.075), (0.013, 0.0165, 0.0185)), (0.8, 0.78, 0.66))
        m.fill(m.ball((s * 0.034, 0.0, 0.076), (0.0085, 0.0115, 0.0125)), BLACK)
        m.fill(m.ball((s * 0.041, 0.006, 0.082), (0.004, 0.0035, 0.0035)), GLINT)
    m.part("Head", (0, 0, 0.11))
    for j in range(8):
        a = (j + 0.5) * math.tau / 8
        c, sn = math.cos(a), math.sin(a)
        ln = 0.1 + 0.018 * math.cos(j * 2.4)
        p = [(c * 0.013, sn * 0.012, 0.11), (c * 0.024, sn * 0.022, 0.11 + ln * 0.5), (c * 0.017, sn * 0.015 - 0.004, 0.11 + ln)]
        m.fill(m.tube(p, [0.0085, 0.0065, 0.0035]), m.mix(m.grain(5), [(0.28, red), (0.55, pink), (9, pale)]), "Head")
    for s in (-1, 1):   # the two long feeding tentacles, a club at each end
        m.fill(m.tube([(s * 0.006, -0.002, 0.11), (s * 0.012, -0.01, 0.21), (s * 0.02, -0.006, 0.25)], [0.004, 0.0036, 0.0036]), pale, "Head")
        m.fill(m.tube([(s * 0.02, -0.006, 0.248), (s * 0.024, -0.002, 0.285)], [0.0085, 0.005]), m.mix(m.Y, [(-0.004, white), (9, pink)]), "Head")
    return m


def curled_octopus():
    v = 0.0075
    m = Sculpt("curled_octopus", v, (-0.27, -0.05, -0.27), (0.27, 0.16, 0.27), 19)
    deep, red, orange, cream = (0.44, 0.17, 0.1), (0.6, 0.28, 0.17), (0.74, 0.42, 0.27), (0.92, 0.82, 0.72)
    n = m.grain() * 0.45 + m.blotch(0.022) * 0.55
    skin = m.mix(n, [(0.36, deep), (0.63, red), (9, orange)])
    m.part("Head", (0, 0.0, 0))
    lean = 0.42   # the bag of its body leans back
    rot = np.array([[1, 0, 0], [0, math.cos(lean), math.sin(lean)], [0, -math.sin(lean), math.cos(lean)]])
    m.fill(m.ball((0, 0.075, -0.052), (0.048, 0.062, 0.052), rot), skin, "Head")
    m.fill(m.ball((0, 0.028, 0.002), (0.038, 0.034, 0.038)), skin, "Head")
    warts = (m.grain(9) > 0.93) & (m.Y > 0.05)
    m.paint(warts, (0.85, 0.6, 0.44), "Head")
    for s in (-1, 1):
        m.fill(m.ball((s * 0.026, 0.055, 0.018), (0.013, 0.015, 0.015)), orange, "Head")
        m.fill(m.ball((s * 0.035, 0.057, 0.022), (0.007, 0.009, 0.01)), (0.86, 0.72, 0.38), "Head")
        m.fill((m.parts["Head"] > 0) & (np.abs(m.Y - 0.057) < v * 0.51) & (np.abs(m.Z - 0.022) < 0.009) & (s * m.X > 0.034), BLACK, "Head")   # a slit pupil
    m.part("Tail", (0, 0.03, -0.02))
    m.fill(m.tube([(0.028, 0.03, -0.008), (0.05, 0.034, 0.004)], [0.012, 0.0085]), cream, "Tail")   # the siphon
    ang = np.arctan2(m.Z, m.X)
    rad = np.hypot(m.X, m.Z)
    web = (rad < 0.066 + 0.02 * np.cos(ang * 8 - math.pi)) & (m.Y < 0.018 - rad * 0.28) & (m.Y > -0.02)
    m.fill(web, np.where(m.Y < -0.012, m.col(cream), skin).astype(np.uint8))
    for j in range(8):
        a = j * math.tau / 8 + math.pi / 8
        nm = m.part("Leg%d" % j, (math.cos(a) * 0.045, 0.0, math.sin(a) * 0.045))
        turn = 0.85 + 0.4 * math.sin(j * 1.9)   # all curl the same way round, some tighter
        pts, rs = [], []
        x, z, h = math.cos(a) * 0.035, math.sin(a) * 0.035, a
        steps = 26
        for i in range(steps + 1):
            t = i / steps
            lift = 0.012 * math.sin(t * math.pi * 2.2 + j) * t + (0.03 * max(0.0, t - 0.75) / 0.25)
            pts.append((x, -0.012 + 0.008 * (1 - t) + max(-0.002, lift), z))
            rs.append(0.0165 * (1 - t) ** 0.85 + 0.0034)
            h += turn * (0.02 + 0.3 * t ** 3)
            x += math.cos(h) * 0.0088
            z += math.sin(h) * 0.0088
        arm = m.tube(pts, rs)
        # Curled arms show a single row of pale suckers along the underside.
        yl = np.full(m.shape, -0.017)
        ac = skin.copy()
        ac[(m.Y < yl)] = m.col(cream)
        m.fill(arm, ac, nm)
    return m


# --- whales and their kin ---------------------------------------------------

def flukes(m, z, span, chord, y, colour, part="Tail"):
    """Level tail flukes: swept back, a notch between them."""
    ax = np.abs(m.X) / span
    lead = z - chord * (0.15 + 1.0 * ax ** 1.25)
    trail = z - chord * (1.02 + 0.42 * ax ** 0.8 - 0.62 * np.clip(ax - 0.05, 0, 1) ** 2 * ax) + chord * 0.3 * np.exp(-(ax / 0.07) ** 2)
    k = (ax <= 1) & (m.Z <= lead) & (m.Z >= trail) & (np.abs(m.Y - y) < m.v * 0.51)
    k |= (ax <= 0.45) & (m.Z <= lead - m.v) & (m.Z >= trail + m.v * 1.5) & (np.abs(m.Y - y) < m.v * 1.01)
    m.fill(k, colour, part)
    return k


def cetacean(name, l, v, seed, knots, paint, tail_z, power=2.0):
    big = l * 0.5 + 0.1 * l
    m = Sculpt(name, v, (-0.27 * l, -0.24 * l, -big), (0.27 * l, 0.4 * l, big), seed)
    k = [(z * l, w * l, t * l, b * l) for z, w, t, b in knots]
    body, up = m.loft(k, power)
    skin = paint(m, up)
    split_tail(m, body, skin, tail_z * l, 0.02 * l)
    return m, body, up, skin


def scaled(pts, l):
    return [(a * l, b * l) for a, b in pts]


def harbour_porpoise():
    l = 1.5
    grey, dark, side, white = (0.21, 0.22, 0.25), (0.14, 0.15, 0.17), (0.5, 0.52, 0.54), (0.88, 0.88, 0.86)

    def paint(m, up):
        n = (m.blotch(0.12) - 0.5) * 0.35 + (m.grain() - 0.5) * 0.18
        z = m.Z / l
        t = up + n - 0.35 * np.clip((z - 0.02) / 0.2, 0, 1) + 0.25 * np.clip(-z / 0.3, 0, 1)
        return m.mix(-t, [(-0.25, dark), (0.12, grey), (0.42, side), (9, white)])
    k = [(0.485, 0.012, 0.012, -0.03), (0.47, 0.036, 0.034, -0.052), (0.42, 0.062, 0.062, -0.07), (0.32, 0.085, 0.085, -0.088), (0.14, 0.1, 0.102, -0.102),
         (0.0, 0.094, 0.1, -0.096), (-0.15, 0.066, 0.076, -0.07), (-0.3, 0.03, 0.045, -0.04), (-0.4, 0.013, 0.026, -0.024), (-0.45, 0.009, 0.015, -0.014)]
    m, body, up, skin = cetacean("harbour_porpoise", l, 0.0225, 21, k, paint, -0.22)
    f, _, _ = m.fin(scaled([(0.05, 0.07), (-0.035, 0.158), (-0.055, 0.158), (-0.075, 0.07)], l))
    m.fill(f & ~body, dark)
    flukes(m, -0.4 * l, 0.125 * l, 0.075 * l, 0, dark)
    for s in (-1, 1):
        f, _, _ = m.plate((s * 0.07 * l, -0.055 * l, 0.27 * l), (s * 0.7, -0.45, -0.75), (0, 0, 1), scaled([(-0.02, -0.03), (0, 0.03), (0.06, 0.028), (0.125, -0.005), (0.11, -0.03), (0.05, -0.034)], l), m.v * 1.5)
        m.fill(f & ~body, dark)
    m.paint((np.abs(m.Y + 0.022 * l - 0.05 * np.clip((0.47 * l - m.Z), 0, 1)) < m.v * 0.51) & (m.Z > 0.405 * l), dark)   # its small smile
    stripe = np.abs(m.Y - (-0.04 * l + (m.Z - 0.3 * l) * 0.22)) < m.v * 0.75
    m.paint(stripe & (m.Z > 0.3 * l) & (m.Z < 0.41 * l), grey)   # mouth to flipper
    eye(m, 0.05 * l, 0.004 * l, 0.405 * l, 0.018, glint=False)
    return m


def white_beaked_dolphin():
    l = 2.6
    v = 0.0305
    black, dark, grey, pale, white = (0.08, 0.09, 0.11), (0.15, 0.16, 0.19), (0.44, 0.46, 0.49), (0.74, 0.76, 0.77), (0.93, 0.93, 0.91)

    def paint(m, up):
        n = (m.blotch(0.24, 0, (1, 0.5, 1.6)) - 0.5) * 0.24
        z = m.Z / l
        skin = m.mix(-(up + n), [(-0.3, black), (0.5, dark), (0.64, grey), (9, white)])
        # A pale blaze from over the eye along the flank, sweeping up and
        # widening into the saddle behind the fin.
        t = np.clip((0.02 - z) / 0.2, 0, 1)
        mid = 0.12 + 0.75 * t ** 1.4
        wide = 0.13 * np.clip((0.3 - z) / 0.1, 0, 1) + 0.3 * t
        flank = np.abs(up + n - mid) / np.maximum(wide, 1e-6)
        inside = (z < 0.29) & (z > -0.3 + 0.05 * (1 - np.abs(up)))
        skin[inside & (flank < 1.3)] = m.col(grey)
        skin[inside & (flank < 0.85)] = m.col(pale)
        # The dark band under it reaches down before the tail.
        skin[(z < -0.24) & (up < 0.1) & (up > -0.75)] = m.col(dark)
        return skin
    k = [(0.43, 0.03, 0.028, -0.05), (0.415, 0.047, 0.05, -0.06), (0.38, 0.065, 0.069, -0.073), (0.3, 0.083, 0.09, -0.09), (0.14, 0.098, 0.109, -0.104),
         (-0.02, 0.091, 0.105, -0.095), (-0.16, 0.061, 0.083, -0.071), (-0.3, 0.025, 0.054, -0.046), (-0.4, 0.011, 0.029, -0.026), (-0.45, 0.008, 0.013, -0.013)]
    m, body, up, skin = cetacean("white_beaked_dolphin", l, v, 23, k, paint, -0.24)
    # The short thick white beak, set off from the round forehead by a crease.
    beak, _ = m.loft([(0.492 * l, 0.017 * l, -0.014 * l, -0.036 * l), (0.475 * l, 0.024 * l, -0.006 * l, -0.044 * l), (0.44 * l, 0.03 * l, -0.001 * l, -0.05 * l), (0.41 * l, 0.036 * l, 0.0, -0.055 * l)], 2.4)
    m.fill(beak & ~body, white)
    m.paint((m.Z > 0.405 * l) & (m.Y < -0.004 * l), white)
    m.paint((np.abs(m.Y + (0.024 + 0.01 * np.clip((0.45 - m.Z / l) / 0.05, 0, 1)) * l) < v * 0.51) & (m.Z > 0.395 * l), dark)   # the mouth line
    f, _, _ = m.fin(scaled([(0.07, 0.085), (0.035, 0.15), (0.0, 0.195), (-0.04, 0.225), (-0.078, 0.236), (-0.06, 0.2), (-0.05, 0.16), (-0.052, 0.08)], l))
    f2, _, _ = m.plate((0, 0, 0), (0, 0, 1), (0, 1, 0), scaled([(0.05, 0.085), (0.02, 0.145), (-0.03, 0.16), (-0.036, 0.08)], l), v * 3)
    m.fill((f | f2) & ~body, black)   # the tall hooked fin
    flukes(m, -0.4 * l, 0.145 * l, 0.085 * l, 0, black)
    for s in (-1, 1):
        f, _, _ = m.plate((s * 0.07 * l, -0.06 * l, 0.27 * l), (s * 0.75, -0.42, -0.7), (0, 0, 1), scaled([(-0.02, -0.035), (0, 0.036), (0.06, 0.034), (0.12, 0.008), (0.175, -0.042), (0.15, -0.046), (0.06, -0.038)], l), v * 2.0)
        m.fill(f & ~body, black)
    eye(m, 0.05 * l, 0.004 * l, 0.372 * l, 0.022, ring=(0.3, 0.32, 0.35))
    return m


def orca():
    l = 7.0
    black, sheen, white, saddle = (0.055, 0.06, 0.07), (0.1, 0.105, 0.12), (0.93, 0.93, 0.91), (0.46, 0.48, 0.5)

    def paint(m, up):
        z = m.Z / l
        skin = m.mix(m.blotch(0.5), [(0.56, black), (9, sheen)])
        # White under the chin and belly, narrow at the flippers, with a lobe
        # that sweeps up and back on each flank.
        low = -0.52 - 0.3 * np.exp(-((z - 0.2) / 0.07) ** 2) + 0.2 * np.clip((z - 0.28) / 0.12, 0, 1)
        skin[(up < low) & (z > -0.34)] = m.col(white)
        t = np.clip((-0.02 - z) / 0.21, 0, 1)
        lobe = (z < -0.02) & (z > -0.23) & (up < -0.55 + 0.72 * t ** 0.6) & (up > -0.95 + 0.95 * t ** 1.3)
        skin[lobe] = m.col(white)
        skin[(up > 0.55 + 0.25 * np.abs(z + 0.13) / 0.06) & (np.abs(z + 0.135) < 0.075)] = m.col(saddle)
        eyep = ((z - 0.355 + 0.1 * (up - 0.3)) / 0.047) ** 2 + ((up - 0.3) / 0.19) ** 2 < 1
        skin[eyep] = m.col(white)
        return skin
    k = [(0.485, 0.018, 0.008, -0.034), (0.47, 0.04, 0.03, -0.054), (0.42, 0.066, 0.062, -0.076), (0.32, 0.092, 0.092, -0.098), (0.16, 0.108, 0.112, -0.112),
         (0.0, 0.104, 0.112, -0.106), (-0.15, 0.076, 0.09, -0.08), (-0.3, 0.034, 0.054, -0.048), (-0.39, 0.016, 0.032, -0.028), (-0.44, 0.011, 0.016, -0.015)]
    m, body, up, skin = cetacean("orca", l, 0.1, 25, k, paint, -0.24)
    f, _, _ = m.fin(scaled([(0.065, 0.09), (0.012, 0.25), (-0.018, 0.312), (-0.034, 0.31), (-0.032, 0.22), (-0.045, 0.09)], l))
    f2, _, _ = m.plate((0, 0, 0), (0, 0, 1), (0, 1, 0), scaled([(0.055, 0.09), (0.01, 0.2), (-0.026, 0.2), (-0.036, 0.09)], l), m.v * 3)
    m.fill((f | f2) & ~body, black)
    k2 = flukes(m, -0.39 * l, 0.15 * l, 0.085 * l, 0, black)
    m.fill(k2 & (m.Y < -m.v * 0.5), white, "Tail")
    for s in (-1, 1):   # broad round paddles
        f, _, _ = m.plate((s * 0.08 * l, -0.062 * l, 0.25 * l), (s * 0.78, -0.5, -0.55), (0, 0, 1), scaled([(-0.02, -0.035), (0, 0.035), (0.07, 0.05), (0.14, 0.035), (0.175, -0.005), (0.15, -0.045), (0.07, -0.05)], l), m.v * 1.7)
        m.fill(f & ~body, black)
    m.paint((np.abs(m.Y + 0.027 * l) < m.v * 0.51) & (m.Z > 0.4 * l), black)
    skinm = (m.parts["Body"] > 0) & (np.abs(m.X) > 0.05 * l)
    m.fill(skinm & (np.abs(m.Y + 0.004 * l) < m.v * 0.51) & (np.abs(m.Z - 0.405 * l) < m.v * 0.51), (0.22, 0.14, 0.1))
    return m


def minke_whale():
    l = 7.5
    dark, slate, grey, white = (0.14, 0.15, 0.17), (0.21, 0.22, 0.25), (0.42, 0.43, 0.45), (0.88, 0.87, 0.84)

    def paint(m, up):
        z = m.Z / l
        n = (m.blotch(0.7) - 0.5) * 0.45 + (m.grain() - 0.5) * 0.12
        skin = m.mix(-(up + n), [(-0.3, dark), (0.3, slate), (0.52, grey), (9, white)])
        for zc in (0.13, -0.08):   # the pale smoky sweeps up its flanks
            d = z - zc + 0.09 * (up - 0.0)
            skin[(np.abs(d) < 0.028) & (np.abs(up + 0.05) < 0.42) & (n > -0.1)] = m.col(grey)
        return skin
    k = [(0.49, 0.006, -0.012, -0.024), (0.46, 0.026, 0.002, -0.04), (0.4, 0.05, 0.022, -0.06), (0.32, 0.072, 0.052, -0.082), (0.2, 0.09, 0.08, -0.1), (0.06, 0.092, 0.09, -0.1),
         (-0.1, 0.076, 0.082, -0.082), (-0.24, 0.046, 0.058, -0.054), (-0.36, 0.018, 0.034, -0.03), (-0.44, 0.01, 0.015, -0.014)]
    m, body, up, skin = cetacean("minke_whale", l, 0.1, 27, k, paint, -0.26, 2.15)
    lines = (np.floor(np.abs(m.X) / m.v + 0.5).astype(int) % 2 == 1) & (up < -0.5) & (m.Z > 0.02 * l) & (m.Z < 0.44 * l)
    m.paint(lines, (0.62, 0.61, 0.6))   # the pleats of its throat
    m.fill((np.abs(m.X) < m.v * 0.51) & (m.Z > 0.33 * l) & (m.Z < 0.46 * l) & (up > 0.5) & (up < 1.7) & (m.Y < curve([(q[0] * l, q[2] * l) for q in k], m.Z)[0] + m.v), dark)   # the ridge along its snout
    jaw = np.abs(m.Y - (-0.022 * l - 0.018 * l * np.clip((0.44 - m.Z / l) / 0.12, 0, 1))) < m.v * 0.51
    m.paint(jaw & (m.Z > 0.33 * l), dark)
    f, _, _ = m.fin(scaled([(-0.12, 0.05), (-0.165, 0.118), (-0.195, 0.128), (-0.19, 0.1), (-0.2, 0.05)], l))
    m.fill(f & ~body, dark)
    flukes(m, -0.4 * l, 0.135 * l, 0.075 * l, 0, dark)
    for s in (-1, 1):
        f, pu, _ = m.plate((s * 0.076 * l, -0.05 * l, 0.22 * l), (s * 0.7, -0.4, -0.75), (0, 0, 1), scaled([(-0.02, -0.022), (0, 0.024), (0.07, 0.022), (0.15, -0.012), (0.145, -0.024), (0.06, -0.026)], l), m.v * 1.6)
        band = (pu > 0.045 * l) & (pu < 0.095 * l)
        m.fill(f & ~body, np.where(band, m.col(white), m.col(dark)).astype(np.uint8))
    skinm = (m.parts["Body"] > 0) & (np.abs(m.X) > 0.05 * l)
    m.fill(skinm & (np.abs(m.Y + 0.016 * l) < m.v * 0.51) & (np.abs(m.Z - 0.33 * l) < m.v * 0.51), BLACK)
    return m


def fin_whale():
    """Only ever seen far out (WhaleSightings): twice the minke and far slimmer."""
    l = 18.0
    dark, slate, grey, white = (0.17, 0.17, 0.18), (0.25, 0.25, 0.26), (0.4, 0.4, 0.4), (0.87, 0.86, 0.82)

    def paint(m, up):
        z = m.Z / l
        n = (m.blotch(1.6) - 0.5) * 0.4 + (m.grain() - 0.5) * 0.1
        skin = m.mix(-(up + n), [(-0.2, dark), (0.4, slate), (0.6, grey), (9, white)])
        chevron = np.abs(z - 0.24 + 0.1 * (1 - up)) < 0.012   # the pale V behind its head
        skin[chevron & (up > 0.1)] = m.col(grey)
        skin[(z > 0.3) & (up < 0.05) & (m.X < 0)] = m.col(white)   # its right jaw is white, its left dark
        return skin
    k = [(0.49, 0.008, -0.004, -0.016), (0.45, 0.026, 0.008, -0.034), (0.38, 0.044, 0.022, -0.052), (0.28, 0.056, 0.042, -0.066), (0.14, 0.064, 0.06, -0.074), (0.0, 0.062, 0.062, -0.07),
         (-0.14, 0.05, 0.056, -0.056), (-0.27, 0.031, 0.043, -0.038), (-0.38, 0.013, 0.027, -0.022), (-0.44, 0.008, 0.012, -0.011)]
    m, body, up, skin = cetacean("fin_whale", l, 0.2, 28, k, paint, -0.24, 2.1)
    lines = (np.floor(np.abs(m.X) / m.v + 0.5).astype(int) % 2 == 1) & (up < -0.5) & (m.Z > 0.0) & (m.Z < 0.44 * l)
    m.paint(lines, (0.6, 0.59, 0.57))
    m.fill(m.ball((0, 0.03 * l, 0.32 * l), (0.012 * l, 0.012 * l, 0.03 * l)), dark)   # the splash guard before its blowholes
    f, _, _ = m.fin(scaled([(-0.18, 0.035), (-0.215, 0.075), (-0.245, 0.092), (-0.24, 0.07), (-0.25, 0.03)], l))
    m.fill(f & ~body & (m.Z >= -0.24 * l), dark)
    m.fill(f & ~body & (m.Z < -0.24 * l), dark, "Tail")
    m.fill((np.abs(m.X) < m.v * 0.51) & (m.Z < -0.25 * l) & (m.Z > -0.42 * l) & (m.Y > 0) & (m.Y < curve([(q[0] * l, q[2] * l) for q in k], m.Z)[0] + m.v), dark, "Tail")   # the ridge down its tail
    flukes(m, -0.41 * l, 0.12 * l, 0.06 * l, 0, dark)
    for s in (-1, 1):
        f, _, _ = m.plate((s * 0.05 * l, -0.035 * l, 0.2 * l), (s * 0.7, -0.4, -0.75), (0, 0, 1), scaled([(-0.01, -0.014), (0, 0.016), (0.05, 0.014), (0.1, -0.008), (0.095, -0.016), (0.04, -0.017)], l), m.v * 1.6)
        m.fill(f & ~body, slate)
    eye(m, 0.04 * l, -0.008 * l, 0.3 * l, 0.1, glint=False)
    return m


def basking_shark():
    l = 7.0
    v = 0.072
    m = Sculpt("basking_shark", v, (-1.75, -1.3, -3.95), (1.75, 1.95, 3.75), 29)
    dark, grey, light, pale = (0.235, 0.235, 0.235), (0.335, 0.33, 0.31), (0.43, 0.415, 0.385), (0.6, 0.58, 0.52)
    inside, gum, slit = (0.7, 0.58, 0.53), (0.86, 0.83, 0.77), (0.07, 0.06, 0.06)
    # A deep head and gill region, then a long taper to a narrow tail stalk.
    k = [(z * l, w * l, t * l, b * l) for z, w, t, b in [(0.43, 0.066, 0.064, -0.09), (0.37, 0.078, 0.075, -0.102), (0.27, 0.083, 0.09, -0.098), (0.12, 0.084, 0.096, -0.09), (-0.03, 0.074, 0.084, -0.075),
                                                              (-0.17, 0.05, 0.058, -0.05), (-0.29, 0.027, 0.034, -0.027), (-0.37, 0.018, 0.02, -0.017), (-0.42, 0.013, 0.018, -0.015)]]
    body, up = m.loft(k, 2.0)
    # Mottled in long pale streaks and clouds, darkest along the back.
    n = (m.blotch(0.34, 0, (1, 0.7, 2.6)) - 0.5) * 1.0 + (m.grain() - 0.5) * 0.14 - up * 0.13
    skin = m.mix(n, [(-0.13, dark), (0.14, grey), (0.33, light), (9, pale)])
    split_tail(m, body, skin, -0.2 * l, 0.1)
    # The mouth: a hoop wider than the head, held wide open to strain the sea,
    # its lower jaw hanging a little behind the upper.
    cy = -0.036 * l
    r = np.hypot(m.X / (0.088 * l), (m.Y - cy) / (0.084 * l))
    lean = m.Z - (0.462 * l + (m.Y - cy) * 0.34)
    flare = 1.0 - 0.2 * np.clip(-lean / (0.13 * l), 0, 1)
    m.fill((r <= flare * 1.04) & (lean <= 0) & (lean > -0.13 * l), skin)
    m.carve((r <= 0.8 * flare) & (lean <= v) & (lean > -0.12 * l))
    # Within: pale skin, then five pairs of gill arches like ribs, and a dark throat.
    wall = (r > 0.72 * flare) & (lean <= -v * 0.6) & (lean > -0.125 * l)
    ribs = np.floor(-lean / (v * 1.0) + 0.5).astype(int) % 3 == 0
    inner = (m.parts["Body"] > 0) & wall & (r <= 0.8 * flare + v * 0.7 / (0.086 * l))
    m.fill(inner, m.mix(ribs * 1.0, [(0.5, inside), (9, (0.36, 0.22, 0.21))]))
    m.fill((r <= 0.9 * flare) & (lean <= -0.105 * l) & (lean > -0.135 * l), slit)
    # The snout: a pointed cone thrust out over the gape and turned up a little.
    nose, _ = m.loft([(0.532 * l, 0.007 * l, 0.066 * l, 0.05 * l), (0.515 * l, 0.017 * l, 0.075 * l, 0.043 * l), (0.485 * l, 0.03 * l, 0.081 * l, 0.036 * l), (0.45 * l, 0.045 * l, 0.083 * l, 0.03 * l), (0.4 * l, 0.06 * l, 0.081 * l, 0.03 * l), (0.33 * l, 0.066 * l, 0.083 * l, 0.03 * l)], 2.0)
    m.fill(nose, skin)
    m.paint(nose & (m.Z > 0.44 * l) & (m.Y < 0.047 * l) & (np.abs(m.X) < 0.03 * l), pale)
    lip = (r > 0.78 * flare) & (r <= 1.06) & (lean > -v * 1.6) & (lean <= 0) & ~(nose & (m.Y > 0.036 * l))
    m.paint(lip, gum)
    # Five gill slits so long they nearly meet above and below.
    for i in range(5):
        m.paint((np.abs(m.Z - (0.322 - 0.0315 * i) * l + m.Y * 0.16) < v * 0.51) & (up < 0.88), slit)
    fincol = m.mix(n, [(-0.02, dark), (9, grey)])
    f, _, _ = m.fin(scaled([(0.08, 0.085), (0.02, 0.19), (-0.02, 0.236), (-0.042, 0.242), (-0.052, 0.225), (-0.05, 0.16), (-0.064, 0.078)], l))
    f2, _, _ = m.plate((0, 0, 0), (0, 0, 1), (0, 1, 0), scaled([(0.068, 0.085), (0.012, 0.185), (-0.034, 0.185), (-0.046, 0.075)], l), v * 3)
    m.fill((f | f2) & ~body, fincol)
    for poly in ([(-0.225, 0.035), (-0.262, 0.076), (-0.28, 0.074), (-0.284, 0.025)], [(-0.25, -0.02), (-0.285, -0.066), (-0.302, -0.064), (-0.302, -0.018)]):
        f, _, _ = m.fin(scaled(poly, l))
        m.fill(f & ~body, dark, "Tail")
    # The tail: a tall crescent, its upper lobe the longer, with a notch near its tip.
    f, _, _ = m.fin(scaled([(-0.375, 0.02), (-0.42, 0.085), (-0.47, 0.18), (-0.515, 0.265), (-0.533, 0.262), (-0.52, 0.215), (-0.528, 0.205), (-0.5, 0.13), (-0.473, 0.055), (-0.463, 0.0), (-0.475, -0.06), (-0.508, -0.145), (-0.5, -0.166), (-0.455, -0.115), (-0.41, -0.055), (-0.375, -0.018)], l))
    f2, _, _ = m.plate((0, 0, 0), (0, 0, 1), (0, 1, 0), scaled([(-0.36, 0.018), (-0.43, 0.09), (-0.475, 0.16), (-0.46, 0.05), (-0.45, 0.0), (-0.46, -0.05), (-0.465, -0.1), (-0.42, -0.06), (-0.36, -0.018)], l), v * 3)
    m.fill(f | f2, fincol, "Tail")
    keel = (np.abs(m.Y) < v * 0.51) & (np.abs(m.X) < 0.03 * l * np.clip((m.Z / l + 0.44) / 0.08, 0, 1) * np.clip((-0.3 - m.Z / l) / 0.05, 0, 1)) & (m.Z < -0.3 * l) & (m.Z > -0.44 * l)
    m.fill(keel, dark, "Tail")
    for s in (-1, 1):
        f, _, _ = m.plate((s * 0.07 * l, -0.055 * l, 0.165 * l), (s * 0.85, -0.36, -0.52), (0, 0, 1), scaled([(-0.02, -0.045), (0, 0.05), (0.08, 0.04), (0.16, 0.004), (0.215, -0.045), (0.2, -0.06), (0.08, -0.05)], l), v * 2.0)
        m.fill(f & ~(m.parts["Body"] > 0), fincol)
        f, _, _ = m.plate((s * 0.04 * l, -0.06 * l, -0.1 * l), (s * 0.6, -0.5, -0.7), (0, 0, 1), scaled([(-0.02, -0.028), (0, 0.028), (0.07, -0.02), (0.035, -0.038)], l), v * 1.6)
        m.fill(f & ~body, dark)
    eye(m, 0.04 * l, 0.054 * l, 0.437 * l, 0.055, ring=light)
    return m


# --- seals, walrus, otter ----------------------------------------------------

def seal(name, l, v, seed, knots, head, paint, colours):
    h = 0.55 if l > 2 else 0.42
    m = Sculpt(name, v, (-0.32 * l, -0.03, -0.56 * l), (0.32 * l, 0.42 * l, 0.6 * l), seed)
    k = [(z * l, w * l, t * l, b * l) for z, w, t, b in knots]
    body, up = m.loft(k, 2.0)
    body &= m.Y >= 0
    skin = paint(m, up)
    dark = colours["flipper"]
    m.part("Tail", (0, 0.07 * l, -0.33 * l))
    m.fill(body & (m.Z >= -0.33 * l), skin)
    m.fill(body & (m.Z < -0.33 * l), skin, "Tail")
    # Hind flippers: a pair, soles together, each a fan of five toes.
    for s in (-1, 1):
        f, pu, pw = m.plate((s * 0.018 * l, 0.045 * l, -0.4 * l), (s * 0.26, 0.05, -1), (s * 0.55, 1, 0), scaled([(-0.02, -0.022), (0.05, -0.04), (0.125, -0.052), (0.105, 0.0), (0.13, 0.05), (0.05, 0.034), (-0.02, 0.02)], l), v * 1.3)
        toes = m.mix((np.floor(pw / v + 0.5).astype(int) % 2) * 1.0, [(0.5, dark), (9, colours["toe"])])
        m.fill(f & (m.Y >= 0), toes, "Tail")
        nm = m.part("LegF%s" % ("L" if s < 0 else "R"), (s * 0.12 * l, 0.05 * l, 0.17 * l))
        f, pu, pw = m.plate((s * 0.11 * l, 0.055 * l, 0.175 * l), (s * 0.8, -0.42, -0.55), (0, 0, 1), scaled([(-0.03, -0.03), (-0.02, 0.04), (0.06, 0.035), (0.11, 0.012), (0.12, -0.02), (0.1, -0.045), (0.03, -0.045)], l), v * 1.5)
        toes = m.mix((pu > 0.095 * l) * 1.0, [(0.5, dark), (9, (0.1, 0.09, 0.09))])
        m.fill(f & (m.Y >= 0), toes, nm)
    # The head turns on the neck, which runs on into it.
    m.part("Head", (0, head["at"][0] * l, head["at"][1] * l))
    hk = [(z * l, w * l, t * l, b * l) for z, w, t, b in head["knots"]]
    hd, hup = m.loft(hk, 2.1)
    m.fill(hd, paint(m, hup), "Head")
    zn = max(q[0] for q in hk)
    ny = head["nose"] * l
    # Two round whisker pads under the nose, with a chin below.
    mz = colours["muzzle"]
    wp = head["pad"] * l
    for s in (-1, 1):
        pad = m.ball((s * wp * 0.72, ny - wp * 0.72, zn - wp * 1.02), (wp, wp * 0.78, wp * 1.12))
        m.fill(pad, mz, "Head")
        roots = pad & (np.abs(m.X) > wp * 0.7) & (m.I[1] % 2 == 0) & (m.I[2] % 2 == 0) & (m.Y < ny - wp * 0.2)
        m.paint(roots, (0.17, 0.15, 0.14), "Head")
    m.fill(m.ball((0, ny - wp * 1.55, zn - wp * 1.8), (wp * 0.95, wp * 0.75, wp * 1.15)), mz, "Head")
    m.paint((np.abs(m.Y - ny + wp * 1.22) < v * 0.51) & (m.Z > zn - wp * 2.6), tuple(c * 0.5 for c in mz), "Head")   # the mouth
    m.fill(m.ball((0, ny, zn - wp * 0.6), (wp * 0.5, wp * 0.36, wp * 0.72)), (0.09, 0.08, 0.08), "Head")   # the nose
    ex, ey, ez, er = head["eye"]
    eye(m, ex * l, ey * l, ez * l, er, "Head", ring=colours["ring"])
    ear = np.hypot(m.Y - (ey - 0.004) * l, m.Z - (ez - 0.055) * l) < v * 0.75
    m.paint(ear & (np.abs(m.X) > 0.03 * l), (0.12, 0.11, 0.1), "Head")
    return m


def grey_seal():
    def paint(m, up):
        n = m.blotch(0.15, 0, (1, 0.8, 1.3)) * 0.72 + m.blotch(0.065, 3) * 0.28
        base = m.mix(-(up + (m.blotch(0.1, 6) - 0.5) * 0.4), [(-0.3, (0.3, 0.31, 0.32)), (0.3, (0.41, 0.41, 0.41)), (0.62, (0.55, 0.54, 0.51)), (9, (0.69, 0.67, 0.62))])
        base[(n > 0.62) & (up > -0.6) & (m.Z < 0.85)] = m.col((0.18, 0.18, 0.19))   # a few big dark blotches
        return base
    k = [(0.4, 0.056, 0.262, 0.13), (0.33, 0.08, 0.256, 0.06), (0.24, 0.115, 0.248, 0.0), (0.12, 0.142, 0.248, -0.012), (-0.02, 0.142, 0.238, -0.012), (-0.16, 0.115, 0.19, -0.006), (-0.28, 0.074, 0.13, 0.0), (-0.37, 0.042, 0.088, 0.012), (-0.43, 0.024, 0.066, 0.024)]
    # A long head: the crown runs straight on into a high, heavy Roman nose.
    head = {"at": (0.19, 0.34), "nose": 0.246, "pad": 0.024, "eye": (0.036, 0.275, 0.462, 0.027),
            "knots": [(0.31, 0.064, 0.254, 0.11), (0.37, 0.058, 0.27, 0.146), (0.42, 0.06, 0.293, 0.172), (0.455, 0.054, 0.3, 0.186), (0.49, 0.042, 0.294, 0.196), (0.53, 0.034, 0.281, 0.204), (0.56, 0.026, 0.264, 0.214)]}
    return seal("grey_seal", 2.2, 0.0235, 31, k, head, paint, {"flipper": (0.2, 0.2, 0.21), "toe": (0.33, 0.33, 0.34), "muzzle": (0.6, 0.58, 0.54), "ring": (0.56, 0.55, 0.52)})


def harbour_seal():
    def paint(m, up):
        n = m.blotch(0.06) * 0.72 + m.blotch(0.028, 3) * 0.28
        base = m.mix(-(up + (m.blotch(0.06, 6) - 0.5) * 0.4), [(-0.45, (0.45, 0.41, 0.35)), (0.25, (0.57, 0.52, 0.44)), (0.6, (0.69, 0.64, 0.55)), (9, (0.82, 0.78, 0.69))])
        base[(n > 0.6) & (up > -0.6)] = m.col((0.74, 0.7, 0.61))   # spots ringed with pale
        base[(n > 0.65) & (up > -0.6)] = m.col((0.24, 0.21, 0.18))
        return base
    k = [(0.38, 0.06, 0.252, 0.13), (0.31, 0.086, 0.25, 0.06), (0.22, 0.126, 0.25, 0.0), (0.1, 0.15, 0.256, -0.012), (-0.04, 0.147, 0.244, -0.012), (-0.18, 0.112, 0.188, -0.006), (-0.29, 0.072, 0.126, 0.0), (-0.38, 0.04, 0.086, 0.012), (-0.44, 0.024, 0.066, 0.024)]
    # A round head like a dog's, with a steep brow and a short muzzle.
    head = {"at": (0.19, 0.32), "nose": 0.236, "pad": 0.024, "eye": (0.045, 0.268, 0.441, 0.0245),
            "knots": [(0.29, 0.068, 0.25, 0.11), (0.35, 0.064, 0.27, 0.146), (0.395, 0.073, 0.303, 0.168), (0.43, 0.069, 0.305, 0.18), (0.458, 0.055, 0.284, 0.192), (0.48, 0.041, 0.261, 0.2), (0.51, 0.03, 0.25, 0.21)]}
    return seal("harbour_seal", 1.6, 0.0175, 33, k, head, paint, {"flipper": (0.32, 0.28, 0.24), "toe": (0.47, 0.42, 0.36), "muzzle": (0.78, 0.73, 0.64), "ring": (0.78, 0.74, 0.65)})


def walrus():
    l = 3.0
    v = 0.036
    m = Sculpt("walrus", v, (-0.95, -0.05, -1.65), (0.95, 1.3, 1.75), 35)
    deep, brown, tan, pink = (0.4, 0.255, 0.2), (0.53, 0.355, 0.28), (0.62, 0.435, 0.35), (0.72, 0.54, 0.46)
    k = [(z * l, w * l, t * l, b * l) for z, w, t, b in [(0.39, 0.085, 0.315, 0.16), (0.32, 0.13, 0.342, 0.08), (0.23, 0.172, 0.35, 0.0), (0.1, 0.192, 0.325, -0.012), (-0.06, 0.182, 0.283, -0.012), (-0.2, 0.14, 0.22, -0.006), (-0.32, 0.085, 0.148, 0.0), (-0.41, 0.045, 0.1, 0.01)]]
    # The thick neck lies in folds.
    w, t, b = curve(k, m.Z)
    roll = 0.022 * np.sin((m.Z + m.Y * 0.35) * 34.0) * np.clip((m.Z - 0.25) / 0.3, 0, 1) * np.clip((1.2 - m.Z) / 0.15, 0, 1)
    cy, h = (t + b) / 2, (t - b) / 2
    up = (m.Y - cy) / h
    body = (np.abs(m.X / (w + roll)) ** 2.15 + np.abs((m.Y - cy) / (h + roll)) ** 2.15 <= 1) & (m.Z >= -0.41 * l) & (m.Z <= 0.39 * l) & (m.Y >= 0)

    def hide(u):
        n = m.blotch(0.2) * 0.75 + m.blotch(0.07, 4) * 0.25
        c = m.mix(n - u * 0.08, [(0.34, deep), (0.62, brown), (9, tan)])
        c[u + (m.blotch(0.12, 5) - 0.5) * 0.4 < -0.55] = m.col(pink)
        return c
    skin = hide(up)
    skin[(roll < -0.013) & (up > -0.8)] = m.col(deep)
    lump = (m.blotch(0.1, 8) > 0.74) & (m.Z > 0.4) & (up > -0.3)
    skin[lump] = m.col(pink)   # the bosses on a bull's neck
    m.part("Tail", (0, 0.22, -1.02))
    m.fill(body & (m.Z >= -1.02), skin)
    m.fill(body & (m.Z < -1.02), skin, "Tail")
    fl, toe = (0.33, 0.215, 0.175), (0.5, 0.345, 0.28)
    for s in (-1, 1):
        f, pu, pw = m.plate((s * 0.08, 0.09, -1.15), (s * 0.5, -0.02, -1), (s, 0.12, 0), scaled([(-0.02, -0.03), (0.05, -0.04), (0.125, -0.055), (0.105, 0.0), (0.125, 0.055), (0.05, 0.045), (-0.02, 0.03)], l), v * 1.8)
        m.fill(f & (m.Y >= 0), m.mix((np.floor(pw / v + 0.5).astype(int) % 3 == 0) * 1.0, [(0.5, toe), (9, fl)]), "Tail")
        nm = m.part("LegF%s" % ("L" if s < 0 else "R"), (s * 0.45, 0.2, 0.55))
        m.fill(m.tube([(s * 0.42, 0.26, 0.6), (s * 0.58, 0.1, 0.6)], [0.135, 0.09]) & (m.Y >= 0), skin, nm)
        f, pu, pw = m.plate((s * 0.54, 0.055, 0.6), (s * 0.85, -0.02, 0.4), (0, 0, 1), scaled([(-0.02, -0.055), (-0.02, 0.05), (0.07, 0.052), (0.12, 0.035), (0.13, 0.0), (0.12, -0.035), (0.08, -0.055)], l), v * 2.2)
        m.fill(f & (m.Y >= 0), m.mix((np.floor(pw / v + 0.5).astype(int) % 3 == 0) * (pu > 0.12) * 1.0, [(0.5, toe), (9, fl)]), nm)
    # A small square head for so big a body.
    m.part("Head", (0, 0.75, 1.0))
    hk = [(0.9, 0.27, 1.02, 0.46), (1.05, 0.25, 1.04, 0.54), (1.16, 0.215, 1.05, 0.6), (1.28, 0.19, 1.02, 0.65), (1.38, 0.16, 0.95, 0.67), (1.43, 0.125, 0.91, 0.69)]
    hd, hup = m.loft(hk, 2.3)
    m.fill(hd, hide(np.maximum(hup, -0.5)), "Head")
    m.fill(m.ball((0, 0.625, 1.34), (0.1, 0.075, 0.1)), brown, "Head")   # the chin
    ivory = m.mix(m.blotch(0.12, 4, (1, 3, 1)), [(0.4, (0.84, 0.78, 0.64)), (9, (0.93, 0.9, 0.79))])
    for s in (-1, 1):
        # Long tusks, near straight down, thick at the root.
        m.fill(m.tube([(s * 0.088, 0.72, 1.45), (s * 0.108, 0.45, 1.462), (s * 0.126, 0.2, 1.43)], [0.05, 0.044, 0.026]), ivory, "Head")
        # Two swollen pads of stiff quill whiskers.
        pad = m.ball((s * 0.095, 0.79, 1.43), (0.125, 0.115, 0.115))
        m.fill(pad, pink, "Head")
        bristle = pad & (m.I[0] % 2 == 0) & (m.I[1] % 2 == 0) & (m.Z > 1.44)
        m.paint(bristle, (0.9, 0.83, 0.68), "Head")
        m.fill(m.ball((s * 0.045, 0.905, 1.455), (0.026, 0.022, 0.04)), (0.12, 0.08, 0.07), "Head")   # nostrils
    eye(m, 0.16, 0.945, 1.27, 0.034, "Head", ring=(0.66, 0.42, 0.34))
    return m


def sink(m, d):
    """Lower a walker onto shorter legs: the legs lose d metres at the top."""
    n = int(round(d / m.v))
    for name, g in m.parts.items():
        x, y, z = m.pivots[name]
        m.pivots[name] = (x, y - n * m.v, z)
        if name.startswith("Leg"):
            foot = int(np.floor(0.03 / m.v)) - m.i0[1]
            m.parts[name] = np.concatenate([g[:, :foot], g[:, foot + n:], np.zeros_like(g[:, :n])], 1)
        else:
            m.parts[name] = np.concatenate([g[:, n:], np.zeros_like(g[:, :n])], 1)


def eurasian_otter():
    v = 0.0135
    m = Sculpt("eurasian_otter", v, (-0.17, -0.02, -0.62), (0.17, 0.32, 0.5), 37)
    dark, brown, light, cream = (0.27, 0.19, 0.13), (0.38, 0.27, 0.19), (0.49, 0.37, 0.27), (0.8, 0.72, 0.6)

    def fur(u, z):
        n = m.blotch(0.03, 0, (0.6, 0.6, 2.2)) * 0.55 + m.grain() * 0.45
        c = m.mix(n + u * -0.06, [(0.36, dark), (0.66, brown), (9, light)])
        c[(u + (m.grain(3) - 0.5) * 0.5 < -0.55) & (z > 0.12)] = m.col(cream)
        c[(u + (m.grain(3) - 0.5) * 0.4 < -0.7) & (z <= 0.12)] = m.col((0.58, 0.48, 0.37))
        return c
    k = [(0.33, 0.045, 0.23, 0.115), (0.26, 0.056, 0.222, 0.09), (0.18, 0.068, 0.206, 0.07), (0.08, 0.07, 0.208, 0.07), (-0.04, 0.076, 0.222, 0.068), (-0.14, 0.08, 0.22, 0.066), (-0.21, 0.066, 0.192, 0.075), (-0.27, 0.044, 0.16, 0.085)]
    body, up = m.loft(k, 2.1)
    m.fill(body, fur(up, m.Z))
    m.part("Tail", (0, 0.13, -0.24))
    t, tu = m.loft([(-0.2, 0.05, 0.176, 0.08), (-0.3, 0.036, 0.145, 0.078), (-0.42, 0.024, 0.104, 0.054), (-0.52, 0.015, 0.075, 0.04), (-0.59, 0.007, 0.058, 0.04)], 2.0)
    m.fill(t, fur(np.maximum(tu, -0.5), m.Z), "Tail")
    m.part("Head", (0, 0.175, 0.3))
    # A broad flat head, small round ears, a wide whiskered muzzle.
    hd, hu = m.loft([(0.27, 0.05, 0.228, 0.118), (0.33, 0.06, 0.24, 0.128), (0.375, 0.06, 0.238, 0.138), (0.41, 0.045, 0.218, 0.142), (0.44, 0.038, 0.2, 0.146), (0.462, 0.028, 0.19, 0.152), (0.472, 0.014, 0.182, 0.162)], 2.2)
    m.fill(hd, fur(hu, m.Z), "Head")
    m.paint((m.Y < 0.172) & (m.Z > 0.3), cream, "Head")
    m.paint((m.Z > 0.455) & (np.abs(m.Y - 0.186) < v * 0.6) & (np.abs(m.X) < 0.014), (0.09, 0.07, 0.07), "Head")
    m.paint((np.abs(m.Y - 0.162) < v * 0.51) & (m.Z > 0.425), (0.3, 0.2, 0.16), "Head")
    for s in (-1, 1):
        m.fill(m.ball((s * 0.052, 0.236, 0.325), (0.012, 0.016, 0.01)), brown, "Head")
    eye(m, 0.04, 0.206, 0.408, 0.0085, "Head", glint=False)
    for z, nm0, hip in ((0.17, "LegF", 0.1), (-0.17, "LegH", 0.12)):
        for s in (-1, 1):
            nm = m.part(nm0 + ("L" if s < 0 else "R"), (s * 0.055, hip, z))
            zf = z + (0.012 if z > 0 else 0.0)
            m.fill(m.tube([(s * 0.05, hip + 0.012, z), (s * 0.066, 0.055, z - (0.0 if z > 0 else 0.022)), (s * 0.068, 0.016, zf)], [0.034 if z > 0 else 0.042, 0.024, 0.018]) & (m.Y >= 0), fur(np.zeros(m.shape), m.Z), nm)
            paw = (np.abs(m.X - s * 0.07) < 0.029) & (m.Z > zf - 0.03) & (m.Z < zf + 0.05) & (m.Y >= 0) & (m.Y < 0.02 - (m.Z - zf) * 0.12)
            m.fill(paw, m.mix((np.floor((m.X - s * 0.07) / v + 0.5).astype(int) % 2 != 0) * (m.Z > zf + 0.024) * 1.0, [(0.5, dark), (9, (0.13, 0.09, 0.07))]), nm)
    sink(m, 0.027)
    return m


ALL = [cod, herring, flounder, common_stingray, conger_eel, edible_crab, lobster, veined_squid, curled_octopus,
       harbour_porpoise, white_beaked_dolphin, orca, minke_whale, fin_whale, basking_shark, grey_seal, harbour_seal, walrus, eurasian_otter]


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
