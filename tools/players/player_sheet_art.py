#!/usr/bin/env python3
"""Paint the player's sheet: shading, seams, stitches, hems and wear for each
part of the body and the clothes, and the masks of the eyes.

Run from the repository root:
    python3 tools/players/player_sheet_art.py
It writes assets/textures/player/player_sheet.png, player_face.png and
data/player_sheet.json (where each part lies on the sheet).

One texel is 1/128 m. A part is a strip of its four sides as seen from
outside, left to right: front (+Z), the outer side, back, the inner side.
The sheet is not a picture of cloth or skin: it is what the material's own
tile is multiplied by (0.5 = unchanged), so one tunic cut serves every fibre,
hide, dye and paint, and one face every skin tone. Shadows shift hue instead
of going to black: cooler on cloth, redder on skin.
player_face.png has the same layout as the "head" part: red the white of the
eye, green the iris, blue the pupil and lash line, alpha beard stubble.
Everything is drawn here by numbers; no outside picture is used.
"""
import json
import re
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SIZE = 512
PAD = 4
PX = 128.0
FRONT, OUT, BACK, IN = range(4)


class Part:
    """One strip: perceptual multipliers, 1.0 = the tile as it is."""

    def __init__(self, name, wf, ws, h, skin=False):
        self.name, self.wf, self.ws, self.h, self.skin = name, wf, ws, h, skin
        self.w = 2 * (wf + ws)
        self.a = np.ones((h, self.w, 3), np.float32)
        self.rng = np.random.default_rng(zlib.crc32(name.encode()))

    def x0(self, face):
        return [0, self.wf, self.wf + self.ws, 2 * self.wf + self.ws][face]

    def fw(self, face):
        return self.wf if face in (FRONT, BACK) else self.ws

    def tone(self, k):
        """Multiplier for a shadow of depth k (above 0) or a light (below 0)."""
        k = np.asarray(k, np.float32)[..., None]
        dark = np.array([0.72, 1.0, 1.02] if self.skin else [1.0, 0.96, 0.84], np.float32)
        light = np.array([1.0, 0.95, 0.88] if self.skin else [1.0, 0.98, 0.88], np.float32)
        return np.where(k > 0, 1.0 - k * dark, 1.0 - k * light)

    def shade(self, face, x, y, w, h, k):
        """Shade a rectangle of a face (face None: the whole strip round)."""
        fx = 0 if face is None else self.x0(face)
        lim = self.w if face is None else self.fw(face)
        x1, x2 = max(0, x), min(lim, x + w)
        y1, y2 = max(0, y), min(self.h, y + h)
        if x2 > x1 and y2 > y1:
            self.a[y1:y2, fx + x1:fx + x2] *= self.tone(np.full((y2 - y1, x2 - x1), k))

    def mask(self, face, m):
        """Shade a face (or the strip) by an array of depths."""
        fx = 0 if face is None else self.x0(face)
        lim = self.w if face is None else self.fw(face)
        self.a[:, fx:fx + lim] *= self.tone(m)

    def tint(self, face, x, y, w, h, rgb):
        fx = 0 if face is None else self.x0(face)
        lim = self.w if face is None else self.fw(face)
        self.a[max(0, y):y + h, fx + max(0, x):fx + min(lim, x + w)] *= np.array(rgb, np.float32)

    def blob(self, face, cx, cy, rx, ry, k, steps=4):
        """A soft patch in a few flat steps, so it reads as painted texels."""
        yy, xx = np.mgrid[0:self.h, 0:self.fw(face)]
        d = np.sqrt(((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2)
        self.mask(face, np.ceil(np.clip(1.0 - d, 0, 1) * steps) / steps * k)

    def warm(self, face, cx, cy, rx, ry, k):
        yy, xx = np.mgrid[0:self.h, 0:self.fw(face)]
        d = np.sqrt(((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2)
        m = (np.ceil(np.clip(1.0 - d, 0, 1) * 4) / 4 * k)[..., None]
        fx = self.x0(face)
        self.a[:, fx:fx + self.fw(face)] *= 1.0 - m * np.array([-0.15, 0.8, 0.75], np.float32)

    def down(self, y, n, k, face=None):
        """A shadow k deep at row y fading over n rows down (n below 0: up)."""
        for i in range(abs(n)):
            self.shade(face, 0, y + (i if n > 0 else -i), 999, 1, k * (1 - i / abs(n)) ** 1.4)

    def corners(self, k, light=0.0):
        """Rounds the box a little: darker at the edges between its sides."""
        for f in range(4):
            w = self.fw(f)
            self.shade(f, 0, 0, 1, self.h, k)
            self.shade(f, w - 1, 0, 1, self.h, k)
            if light:
                self.shade(f, 1, 0, 1, self.h, -light)
                self.shade(f, w - 2, 0, 1, self.h, -light)

    def grain(self, k):
        n = self.rng.random((self.h, self.w)) - 0.5
        self.mask(None, np.round(n * 4) / 2 * k)

    def patches(self, n, k, rmin=3, rmax=8):
        for _ in range(n):
            f = int(self.rng.integers(4))
            self.blob(f, self.rng.uniform(0, self.fw(f)), self.rng.uniform(0, self.h),
                      self.rng.uniform(rmin, rmax), self.rng.uniform(rmin, rmax) * 1.3, k * self.rng.uniform(-1, 1), 3)

    # --- cloth and leather ---

    def folds(self, y0, y1, n, k, grow=0):
        """Upright folds: a dark line with a light one beside it, wandering.
        grow 1 deepens them downwards, -1 upwards."""
        for f in range(4):
            w = self.fw(f)
            if w < 8:
                continue
            for i in range(max(1, round(n * w / self.wf))):
                x = float(self.rng.uniform(2, w - 3))
                a = y0 + int(self.rng.integers(0, max(1, (y1 - y0) // 4)))
                b = y1 - int(self.rng.integers(0, max(1, (y1 - y0) // 4)))
                if grow > 0:
                    b = y1
                if grow < 0:
                    a = y0
                for y in range(a, b):
                    t = (y - a) / max(1, b - a)
                    s = {1: t, -1: 1 - t, 0: np.sin(t * np.pi)}[grow] ** 0.8
                    self.shade(f, int(x), y, 1, 1, k * s)
                    self.shade(f, int(x) + 1, y, 1, 1, k * 0.45 * s)
                    self.shade(f, int(x) - 1, y, 1, 1, -k * 0.5 * s)
                    if self.rng.random() < 0.12:
                        x = np.clip(x + self.rng.choice([-1, 1]), 1, w - 3)

    def stitch_row(self, y, face=None, k=-0.22, on=2, off=2):
        w = self.w if face is None else self.fw(face)
        for x in range(0, w, on + off):
            self.shade(face, x, y, on, 1, k)
            self.shade(face, x + on, y, off, 1, 0.12)

    def seam(self, face, x, y0, y1, lace=False):
        """An upright seam: a dark line, with stitches (or lacing) across it."""
        self.shade(face, x, y0, 1, y1 - y0, 0.34)
        self.shade(face, x + 1, y0, 1, y1 - y0, -0.06)
        for y in range(y0 + 1, y1 - 1, 5 if lace else 4):
            if lace:
                self.tint(face, x - 2, y, 5, 1, [1.34, 1.32, 1.22])
                self.shade(face, x - 2, y + 1, 5, 1, 0.24)
            else:
                self.shade(face, x - 1, y, 3, 1, -0.2)

    def hem(self, y, kind):
        """The bottom edge at row y (the last row of cloth)."""
        if kind == "fibre":
            self.shade(None, 0, y - 4, self.w, 1, 0.16)
            self.stitch_row(y - 3)
            for x in range(self.w):       # frayed ends
                if self.rng.random() < 0.45:
                    self.shade(None, x, y - int(self.rng.integers(0, 2)), 1, 2, 0.32)
        elif kind == "leather":
            self.shade(None, 0, y - 1, self.w, 2, 0.24)
            self.shade(None, 0, y - 2, self.w, 1, -0.12)
            self.stitch_row(y - 4, k=-0.3, on=2, off=1)
        else:
            self.band(y - 6)
            self.shade(None, 0, y, self.w, 1, 0.3)

    def band(self, y, face=None):
        """A woven trim five rows deep: diamonds between two dark lines."""
        w = self.w if face is None else self.fw(face)
        for r in (0, 5):
            self.shade(face, 0, y + r, w, 1, 0.42)
        for x in range(w):
            c = x % 6
            for r in range(1, 5):
                lit = abs(c - 2.5) + abs(r - 2.5) < 2.2
                if lit:
                    self.tint(face, x, y + r, 1, 1, [1.3, 1.27, 1.12])
                else:
                    self.tint(face, x, y + r, 1, 1, [0.78, 0.6, 0.52])

    def mud(self, y0, y1, k):
        """Mud, thickest at the bottom, breaking up into splashes above: in
        clumps a few texels wide, since single specks read as noise."""
        n = np.array(Image.fromarray(self.rng.random((self.h // 3 + 2, self.w // 4 + 2)).astype("float32"))
                     .resize((self.w, self.h), Image.BICUBIC))
        for y in range(max(y0, 0), y1):
            t = (y - y0 + 1) / (y1 - y0)
            for x in range(self.w):
                d = t * 0.95 - 0.05 - n[y, x]
                if d > 0:
                    self.tint(None, x, y, 1, 1, 1.0 - k * (0.9 if d > 0.18 else 0.5) * np.array([0.8, 1.0, 1.22]))


PARTS = []


def part(*args, **kw):
    p = Part(*args, **kw)
    PARTS.append(p)
    return p


# --- the body ---------------------------------------------------------------

def head(name="head", worn=1.0):
    """A weathered grown-up face (Block, 2026-12-28: the first one looked
    like a doll's): colour that comes from sun and age, not rouge; narrow
    eyes in the brow's shade; a mouth hardly redder than the skin. worn: how deep the lines go (a
    woman's face, head_f, has half of a man's)."""
    p = part(name, 36, 36, 36, skin=True)
    fine = worn < 1.0
    c = 18
    F = FRONT
    p.corners(0.07)
    p.patches(16, 0.05, 2, 6)
    p.down(0, 10, 0.24)                           # under the hair's edge, all round
    # Forehead: lit, with two broken lines across it.
    p.blob(F, c, 7.5, 11, 3.5, -0.04)
    for x, y, n in ((11, 6, 5), (18, 6, 7), (9, 8, 3), (14, 8, 8), (24, 8, 3)):
        p.shade(F, x, y, n, 1, 0.075 * worn)
    p.shade(F, c - 2, 10, 1, 2, 0.12 * worn)             # the frown's
    p.shade(F, c + 1, 9, 1, 3, 0.09 * worn)
    for s in (-1, 1):
        at = lambda x, w=1: int(c + x) if s > 0 else int(c - x - w)
        ex = c + s * 7.5
        p.blob(F, ex, 14.5, 6, 3.8, 0.13)       # the socket, deepest by the nose
        p.blob(F, c + s * 3.4, 14, 2.2, 3.6, 0.17)
        p.shade(F, at(4, 7), 12, 7, 1, 0.05)      # the fold of the lid
        p.shade(F, at(4, 7), 16, 7, 1, 0.1 * worn)       # the lower lid and the bag under it
        p.shade(F, at(4, 4), 17, 4, 1, 0.12 * worn)
        p.shade(F, at(5, 5), 18, 5, 1, 0.07 * worn)
        p.shade(F, at(12), 13, 2, 1, 0.1 * worn)         # crow's feet
        p.shade(F, at(12), 15, 2, 1, 0.1 * worn)
        # Cheekbone, and the hollow under it down to the jaw.
        p.blob(F, c + s * 10.5, 19.5, 4.8, 2.2, -0.09)
        p.blob(F, c + s * 12.5, 26, 4.6, 6.5, 0.15 if not fine else 0.1)
        p.warm(F, c + s * 9, 21, 7, 4, 0.075)
        # From the wing of the nose past the corner of the mouth.
        for x, y, n, k in ((5, 24, 1, 0.09), (6, 25, 2, 0.1), (7, 27, 3, 0.09)):
            p.shade(F, at(x), y, 1, n, k * worn)
        p.shade(F, at(2), 16, 1, 7, 0.1)          # the side of the bridge
        p.shade(F, at(3), 21, 1, 3, 0.12)         # over the wing
        p.tint(F, at(1, 2), 24, 2, 1, [0.5, 0.42, 0.42])   # nostril
    p.shade(F, c - 1, 13, 2, 8, -0.07)            # bridge
    p.shade(F, c - 1, 21, 2, 2, -0.1)             # tip
    p.warm(F, c, 22, 4, 3, 0.1)
    p.shade(F, c - 4, 25, 8, 1, 0.22)             # the nose's shadow on the lip
    p.shade(F, c - 1, 26, 2, 1, 0.08)
    # Mouth: thin, closed, a little crooked; a woman's lips are fuller.
    p.tint(F, c - 4, 27, 8, 1, [0.92, 0.84, 0.82] if not fine else [0.9, 0.74, 0.72])
    p.tint(F, c - 5, 28, 10, 1, [0.52, 0.42, 0.4] if not fine else [0.58, 0.44, 0.43])
    p.tint(F, c - 6, 28, 1, 1, [0.78, 0.72, 0.7])
    p.tint(F, c + 5, 28, 1, 1, [0.7, 0.62, 0.6])
    p.tint(F, c - 4, 29, 8, 1, [0.99, 0.87, 0.84] if not fine else [1.0, 0.8, 0.78])
    if fine:
        p.tint(F, c - 3, 30, 5, 1, [0.98, 0.87, 0.85])
        p.shade(F, c - 2, 31, 4, 1, 0.09)
    else:
        p.tint(F, c + 6, 29, 1, 1, [0.86, 0.82, 0.8])
        p.shade(F, c - 3, 30, 6, 1, 0.1)
    p.blob(F, c, 32.6, 4.5, 2, -0.08)             # chin
    p.shade(F, c, 32, 1, 2, 0.06 * worn)
    p.down(35, -4, 0.22)                          # under the jaw
    # Sun, old spots, never the same on both sides.
    for x, y, k in ((9, 20, 0.09), (12, 21, 0.07), (14, 20, 0.06), (23, 21, 0.08), (26, 20, 0.07), (28, 22, 0.09), (10, 23, 0.06),
                    (27, 30, 0.12), (13, 5, 0.09), (25, 24, 0.06)):
        p.shade(F, x, y, 1, 1, k)
    # Dirt in clumps: the temple, the jaw and across one cheek.
    for x, y, rx, ry, k in ((4, 9, 4, 5, 0.12), (8, 31, 5, 3, 0.12), (29, 27, 5, 4, 0.06), (22, 4, 5, 2.4, 0.07)):
        p.blob(F, x, y, rx, ry, k * worn, 2)
    for f in (OUT, IN):
        ear = 19.5 if f == OUT else 16.5
        p.blob(f, ear, 18, 6, 7, 0.22)            # round the ear
        # The ear itself (people_shapes.nose lays it over this place): its
        # rim lit, a dark hollow and a warm lobe.
        p.shade(f, int(ear) - 3, 14, 6, 9, -0.16)
        p.warm(f, ear, 18.5, 5, 6, 0.12)
        p.shade(f, int(ear) - 1, 16, 2, 4, 0.3)
        p.shade(f, int(ear) - (2 if f == OUT else -1), 17, 1, 2, 0.2)
        fwd = 8 if f == OUT else 27               # the cheek is nearest the face
        p.blob(f, fwd, 26, 9, 6, 0.14)
        p.blob(f, fwd - 2 if f == OUT else fwd + 2, 19.5, 6, 2, -0.05)
        p.shade(f, 0, 30, 36, 1, 0.06)
    p.down(35, -9, 0.2, BACK)
    p.grain(0.03)

    # The masks: eyes 7 wide and 2 high under the lashes, looking ahead.
    m = np.zeros((36, p.w, 4), np.float32)
    for s in (-1, 1):
        x = 7 if s < 0 else 22
        inner = lambda i: x + 6 - i if s < 0 else x + i   # texels out from the nose
        for i in range(0, 7):
            m[13, inner(i), 2] = 0.8 if i else 0.45
        m[14 if not fine else 13, inner(7), 2] = 0.4   # the outer corner, or a longer lash
        for i in range(1, 7):
            m[14, inner(i), 0] = 1.0
        for i in range(2, 6):
            m[15, inner(i), 0] = 0.9
        for i in (2, 3, 4):
            m[14:16, inner(i), 0] = 0.0
            m[14:16, inner(i), 1] = 1.0
        m[14, inner(3), 1] = 0.0
        m[14, inner(3), 2] = 1.0
    rng = np.random.default_rng(5)
    for f in (FRONT, OUT, IN):
        for y in range(23, 36):
            for x in range(36):
                d = 1.0
                if f == FRONT:
                    if 26 < y < 31 and abs(x - 17.5) < 5.5:
                        d = 0.0
                    elif y < 26:
                        d = 0.0 if abs(x - 17.5) < 12 else 0.5
                else:
                    near = x if f == OUT else 35 - x
                    d = 1.0 if near < 17 and y > 24 else 0.0
                m[y, p.x0(f) + x, 3] = d * (0.6 + 0.4 * rng.random())
        if f == FRONT:
            m[26, 12:24, 3] = 0.8
    return m


def body():
    p = part("neck", 16, 16, 12, skin=True)
    p.down(0, 9, 0.42)
    p.shade(FRONT, 5, 5, 1, 6, 0.10)
    p.shade(FRONT, 10, 5, 1, 6, 0.10)

    p = part("chest", 52, 30, 58, skin=True)
    p.corners(0.08)
    c = 26
    p.down(0, 6, 0.16)
    for s in (-1, 1):
        for i in range(17):                                # collar bones
            x = c + s * (3 + i) - (1 if s < 0 else 0)
            p.shade(FRONT, x, 5 - i // 7, 1, 1, -0.08)
            p.shade(FRONT, x, 6 - i // 7, 1, 1, 0.12)
        p.blob(FRONT, c + s * 11, 14, 10, 7, -0.05)        # chest
        for i in range(18):
            x = c + s * (3 + i) - (1 if s < 0 else 0)
            p.shade(FRONT, x, 21 - (i * i) // 90, 1, 1, 0.16)
        p.tint(FRONT, c + s * 13 - 1, 17, 2, 2, [0.86, 0.7, 0.68])
        for r in range(4):                                 # ribs
            p.shade(FRONT, c + s * (15 + r % 2) - 4, 27 + r * 4, 9, 1, 0.055)
        for r in range(3):                                 # belly
            p.shade(FRONT, c + s * 4 - 3, 31 + r * 7, 6, 1, 0.07)
        p.blob(BACK, c + s * 12, 15, 9, 10, -0.05)         # shoulder blades
        p.shade(BACK, c + s * 6 - 1, 12, 1, 14, 0.11)
        p.shade(BACK, c + s * 12 - 5, 26, 10, 1, 0.09)
    p.shade(FRONT, c - 1, 9, 1, 34, 0.10)
    p.shade(FRONT, c, 9, 1, 34, 0.05)
    p.shade(FRONT, c - 1, 46, 2, 2, 0.32)                  # navel
    p.shade(BACK, c - 1, 6, 2, 46, 0.12)
    for f in (OUT, IN):
        p.blob(f, 15, 4, 12, 15, 0.26)                     # armpit
        for r in range(5):
            p.shade(f, 4, 24 + r * 4, 22, 1, 0.05)
    p.down(57, -8, 0.14)
    p.grain(0.018)

    p = part("pelvis", 46, 26, 26, skin=True)
    p.corners(0.08)
    p.down(25, -10, 0.2)
    p.shade(BACK, 22, 6, 2, 18, 0.2)

    p = part("upper_arm", 15, 15, 46, skin=True)
    p.corners(0.07)
    p.blob(OUT, 7, 10, 7, 9, -0.06)                        # shoulder muscle
    for i in range(7):
        p.shade(OUT, 1 + i, 17 + i // 2, 1, 1, 0.1)
        p.shade(OUT, 13 - i, 17 + i // 2, 1, 1, 0.1)
    p.blob(FRONT, 7, 27, 5, 9, -0.05)
    p.shade(IN, 0, 0, 15, 46, 0.09)
    p.down(4, 14, 0.18, IN)
    p.warm(BACK, 7, 42, 7, 6, 0.16)                        # elbow
    p.shade(BACK, 4, 40, 7, 1, 0.13)
    p.shade(FRONT, 3, 42, 9, 1, 0.14)                      # the crook
    p.grain(0.018)

    p = part("forearm", 14, 14, 36, skin=True)
    p.corners(0.07)
    p.blob(OUT, 6, 9, 6, 9, -0.05)
    p.shade(IN, 0, 0, 14, 36, 0.07)
    p.shade(FRONT, 6, 14, 1, 16, 0.05)
    p.shade(FRONT, 8, 18, 1, 14, 0.05)
    p.shade(None, 0, 33, p.w, 1, 0.1)                      # wrist crease
    p.warm(BACK, 7, 2, 7, 5, 0.12)
    p.grain(0.018)

    # The hand hangs with its back outward: front is the thumb's edge.
    p = part("hand", 8, 11, 16, skin=True)
    p.corners(0.06)
    for f in (OUT, IN):
        for i, x in enumerate((2, 5, 8)):                  # between the fingers
            p.shade(f, x, 7, 1, 9, 0.3)
        p.warm(f, 5.5, 6.5, 6, 2.5, 0.2)
        p.shade(f, 0, 11, 11, 1, 0.09)
    for x in (0, 3, 6, 9):
        p.tint(OUT, x, 14, 2, 2, [1.07, 1.02, 1.0])        # nails
    p.shade(IN, 0, 0, 11, 7, 0.08)
    p.down(0, 3, 0.1)
    p.warm(FRONT, 4, 13, 5, 5, 0.15)

    p = part("thigh", 21, 21, 58, skin=True)
    p.corners(0.07)
    p.shade(IN, 0, 0, 21, 58, 0.09)
    p.down(0, 18, 0.18)
    p.blob(FRONT, 10, 24, 7, 16, -0.05)
    p.shade(OUT, 10, 14, 1, 34, 0.05)
    p.warm(FRONT, 10, 55, 9, 8, 0.08)
    p.shade(BACK, 4, 56, 13, 1, 0.15)
    p.grain(0.018)

    p = part("shin", 19, 19, 54, skin=True)
    p.corners(0.07)
    p.warm(FRONT, 9.5, 4, 8, 6, 0.09)                      # knee
    p.shade(FRONT, 4, 9, 11, 1, 0.13)
    p.shade(FRONT, 9, 12, 2, 36, -0.05)                    # shin bone
    p.blob(BACK, 9.5, 17, 8, 14, -0.05)                    # calf
    p.shade(BACK, 9, 22, 1, 16, 0.08)
    p.shade(IN, 0, 0, 19, 54, 0.06)
    for f in (OUT, IN):
        p.blob(f, 9.5, 49, 3, 3, -0.09)                    # ankle bone
    p.down(53, -5, 0.12)
    p.grain(0.018)

    p = part("foot", 19, 32, 12, skin=True)
    for i, x in enumerate((6, 10, 13, 16)):
        p.shade(FRONT, x, 5, 1, 7, 0.32)                   # toes
    p.shade(FRONT, 1, 7, 4, 2, -0.08)
    p.warm(FRONT, 9, 10, 10, 5, 0.15)
    p.down(11, -4, 0.3)
    p.grain(0.02)


# --- clothes ----------------------------------------------------------------

def tunic(kind):
    leather = kind == "leather"
    lit = 0.05 if leather else 0.025
    p = part("tunic_" + kind, 54, 32, 58)
    c = 27
    p.patches(10 if leather else 6, 0.09 if leather else 0.05)
    p.folds(26, 58, 8, 0.17 if leather else 0.2, grow=1)   # gathered by the belt
    p.corners(0.1, lit)
    p.down(0, 7, 0.34)                                      # under the collar
    for f in (OUT, IN):
        p.blob(f, 16, 5, 14, 19, 0.44)                     # armpit
        for y in range(18, 56):                             # the side the arm shades
            p.shade(f, 9, y, 14, 1, 0.07)
    for f in (FRONT, BACK):                                 # the sleeve's shade
        for x in range(5):
            k = 0.2 * (1 - x / 5) ** 1.3
            p.shade(f, x, 4, 1, 44, k)
            p.shade(f, p.wf - 1 - x, 4, 1, 44, k)
        p.stitch_row(1, f)
    # Creases pulled from the armpit toward the chest.
    for s in (-1, 1):
        for n in range(3):
            for i in range(12 - n * 2):
                x = c + s * (25 - i) - (1 if s < 0 else 0)
                y = 9 + n * 6 + i // 3
                p.shade(FRONT, x, y, 1, 1, 0.13 * (1 - i / 12))
                p.shade(FRONT, x, y - 1, 1, 1, -0.05 * (1 - i / 12))
                p.shade(BACK, x, y, 1, 1, 0.12 * (1 - i / 12))
    p.seam(OUT, 16, 20, 57, leather)
    p.seam(IN, 16, 20, 57, leather)
    # The neck opening: a slit bound at its edges.
    deep = 17 if kind != "cloth" else 20
    if kind == "cloth":
        for i in range(deep):
            hw = max(1, round(8 * (1 - i / deep)))
            p.tint(FRONT, c - hw, i, hw * 2, 1, [0.34, 0.3, 0.3])
            for s in (-1, 1):
                x = c + s * hw + (0 if s > 0 else -2)
                p.tint(FRONT, x, i, 2, 1, [0.78, 0.6, 0.52] if (i // 2) % 2 else [1.26, 1.22, 1.1])
    else:
        p.tint(FRONT, c - 6, 0, 12, 3, [0.42, 0.38, 0.38])
        p.tint(FRONT, c - 1, 3, 2, deep - 3, [0.4, 0.36, 0.36])
        for s in (-1, 1):
            x = c + (1 if s > 0 else -2)
            p.shade(FRONT, x, 3, 1, deep - 2, -0.16)
            p.shade(FRONT, x + s, 3, 1, deep - 2, 0.1)
        p.shade(FRONT, c - 7, 3, 6, 1, -0.16)
        p.shade(FRONT, c + 1, 3, 6, 1, -0.16)
        if leather:
            for y in range(5, deep - 1, 4):                 # crossed lacing
                for i in range(6):
                    p.tint(FRONT, c - 3 + i, y + i // 2, 1, 1, [1.36, 1.34, 1.24])
                    p.tint(FRONT, c + 2 - i, y + i // 2, 1, 1, [1.36, 1.34, 1.24])
    if kind == "fibre":                                     # a darn
        for y in range(5):
            for x in range(7):
                p.shade(FRONT, 36 + x, 33 + y, 1, 1, 0.16 if (x + y) % 2 else -0.12)
    p.down(57, -6, 0.3)
    p.grain(0.03)

    p = part("skirt_" + kind, 58, 38, 50)
    p.patches(8 if leather else 5, 0.09 if leather else 0.05)
    p.folds(0, 50, 9, 0.2, grow=-1)
    p.folds(8, 50, 6, 0.15, grow=0)
    p.corners(0.1, lit)
    p.down(0, 8, 0.42)                                      # under the belt
    p.blob(FRONT, 29, 40, 5, 26, 0.12)                     # falls between the legs
    p.seam(OUT, 19, 6, 44, leather)
    p.seam(IN, 19, 6, 44, leather)
    if leather:
        for x in range(0, p.w, 4):                          # cut fringe
            p.shade(None, x, 43, 1, 7, 0.4)
            p.shade(None, x + 1, 43, 1, 7, -0.05)
        p.stitch_row(40, k=-0.28, on=2, off=1)
        p.down(49, -3, 0.16)
    else:
        p.hem(49, kind)
    p.mud(36, 50, 0.3)
    p.grain(0.03)

    p = part("sleeve_" + kind, 18, 18, 48)
    p.patches(5, 0.06)
    p.folds(4, 30, 3, 0.14)
    p.corners(0.09, lit)
    p.stitch_row(4)                                         # set in at the shoulder
    p.shade(None, 0, 5, p.w, 1, 0.16)
    p.shade(IN, 0, 0, 18, 48, 0.12)
    p.down(6, 14, 0.24, IN)
    for i, y in enumerate((36, 39, 42, 45)):                # elbow creases
        p.shade(FRONT, 2 + i % 2 * 3, y, 12, 1, 0.16)
        p.shade(FRONT, 2 + i % 2 * 3, y + 1, 12, 1, -0.05)
    p.blob(BACK, 9, 45, 7, 6, -0.1)                         # worn at the elbow
    p.grain(0.03)

    # A short sleeve is the same cut stopped above the elbow.
    p = part("short_sleeve_" + kind, 18, 18, 30)
    p.patches(4, 0.06)
    p.folds(6, 28, 4, 0.17, grow=1)
    p.corners(0.09, lit)
    p.stitch_row(4)
    p.shade(None, 0, 5, p.w, 1, 0.16)
    p.shade(IN, 0, 0, 18, 30, 0.12)
    p.down(6, 12, 0.24, IN)
    p.hem(29, kind)
    p.grain(0.03)

    p = part("cuff_" + kind, 17, 17, 34)
    p.patches(4, 0.06)
    p.folds(2, 28, 3, 0.16)
    p.corners(0.09, lit)
    p.shade(IN, 0, 0, 17, 34, 0.1)
    p.seam(IN, 8, 1, 27, leather)
    p.hem(33, kind)
    p.grain(0.03)

    p = part("trouser_" + kind, 24, 24, 62)
    p.patches(6, 0.07)
    p.folds(0, 40, 4, 0.17)
    p.corners(0.1, lit)
    p.down(0, 22, 0.32)                                     # under the tunic
    p.shade(IN, 0, 0, 24, 62, 0.13)
    p.seam(OUT, 12, 2, 60, leather)
    for i, y in enumerate((50, 53, 57)):
        p.shade(BACK, 3 + i * 2, y, 15, 1, 0.17)
    p.blob(FRONT, 12, 57, 9, 8, -0.12)                      # worn at the knee
    if kind == "fibre":                                     # a knee patch
        p.shade(FRONT, 5, 49, 14, 13, 0.09)
        for x in range(5, 19, 3):
            p.shade(FRONT, x, 49, 2, 1, -0.26)
        for y in range(50, 62, 3):
            p.shade(FRONT, 5, y, 1, 2, -0.26)
            p.shade(FRONT, 18, y, 1, 2, -0.26)
    p.grain(0.03)

    p = part("shin_" + kind, 21, 21, 52)
    p.patches(5, 0.07)
    p.corners(0.1, lit)
    p.down(0, 6, 0.3)
    p.folds(6, 40, 4, 0.17)
    p.shade(IN, 0, 0, 21, 52, 0.11)
    p.seam(OUT, 10, 8, 46, leather)
    for y in (33, 37, 41):                                  # slack over the shoe
        for f in range(4):
            x = int(p.rng.integers(0, 6))
            p.shade(f, x, y, 14, 1, 0.2)
            p.shade(f, x, y - 1, 14, 1, -0.07)
    p.mud(24, 52, 0.3)
    p.grain(0.03)


def shoes():
    # Strips of cloth wound round the foot and ankle.
    for name, wf, ws, h in (("wrap_ankle", 20, 20, 18), ("wrap_foot", 21, 34, 12)):
        p = part(name, wf, ws, h)
        for x in range(p.w):
            for y in range(h):
                r = (y + x * 0.3) % 5
                if r < 1:
                    p.shade(None, x, y, 1, 1, 0.24)
                elif r < 2:
                    p.shade(None, x, y, 1, 1, -0.05)
        p.corners(0.1)
        p.mud(8 if name == "wrap_ankle" else -2, h, 0.24)
        if name == "wrap_foot":
            p.down(h - 1, -3, 0.34)
        p.grain(0.04)
    p = part("shoe_ankle", 20, 20, 18)
    p.corners(0.1, 0.05)
    p.patches(4, 0.08)
    p.down(0, 4, 0.3)
    p.folds(3, 18, 4, 0.16)
    p.seam(BACK, 9, 2, 18, True)
    p.mud(6, 18, 0.24)
    p.grain(0.03)
    p = part("shoe_foot", 21, 34, 12)
    p.corners(0.1, 0.05)
    p.patches(4, 0.08)
    for x in range(1, 20, 3):                               # the gathered toe
        p.shade(FRONT, x, 2, 1, 5, 0.28)
        p.shade(FRONT, x + 1, 2, 1, 5, -0.1)
    p.stitch_row(8, k=-0.24, on=1, off=1)
    p.shade(None, 0, 9, p.w, 3, 0.26)                       # sole
    p.mud(1, 12, 0.26)
    p.grain(0.03)
    p = part("fur_foot", 23, 37, 14)
    for _ in range(120):
        x, y = int(p.rng.integers(0, p.w)), int(p.rng.integers(-2, 12))
        n = int(p.rng.integers(2, 5))
        p.shade(None, x, y, 1, n, 0.17)
        p.shade(None, x + 1, y, 1, n, -0.09)
    p.down(13, -3, 0.34)
    p.mud(5, 14, 0.3)


def trade():
    # Aprons and other flat pieces: front only is seen, the rest is their edge.
    for name, h in (("apron_top", 46), ("apron_low", 34)):
        p = part(name, 38, 2, h)
        p.patches(7, 0.12, 3, 9)
        p.folds(4 if name == "apron_low" else 26, h, 5, 0.15, grow=1 if name == "apron_top" else 0)
        for x in (2, 35):
            for y in range(2, h - 1, 3):
                p.shade(FRONT, x, y, 1, 2, -0.24)
        p.shade(FRONT, 0, 0, 1, h, 0.18)
        p.shade(FRONT, 37, 0, 1, h, 0.18)
        if name == "apron_top":
            p.stitch_row(2, FRONT)
            p.down(h - 1, -5, 0.3, FRONT)
        else:
            p.down(0, 5, 0.36, FRONT)
            p.stitch_row(h - 3, FRONT)
            p.blob(FRONT, 12, 18, 8, 10, 0.16)
            p.mud(h - 9, h, 0.24)
        p.grain(0.035)


def lock():
    """A strip for tufts of fur and locks of hair on the rigged people
    (tools/players/rig): lit at the root, darker toward the tip."""
    p = part("lock", 26, 6, 60)
    for y in range(p.h):
        p.shade(None, 0, y, p.w, 1, 0.02 + 0.26 * min(1.0, y / 34.0))


def strands():
    """Hair (tools/players/rig, slot "hair"): strands down its length, lit
    where the crown turns to the sky and darker toward the tips."""
    p = part("strands", 26, 6, 60)
    for y in range(p.h):
        p.shade(None, 0, y, p.w, 1, 0.02 + 0.26 * min(1.0, y / 34.0))
    x = 0
    while x < p.w:
        w = int(p.rng.integers(1, 4))
        k = float(p.rng.choice([-0.3, -0.16, 0.0, 0.14, 0.26]))
        y = 0
        while y < p.h:
            n = int(p.rng.integers(9, 26))
            p.shade(None, x, y, w, n, k + float(p.rng.uniform(-0.06, 0.06)))
            y += n
            k *= 0.7
        x += w


def pack():
    """Shelves, tallest first; a part goes on the first shelf with room."""
    where = {}
    shelves = []   # [y, height, x so far]
    y = PAD
    for p in sorted(PARTS, key=lambda q: (-q.h, -q.w, q.name)):
        for s in shelves:
            if p.h <= s[1] and s[2] + p.w + PAD <= SIZE:
                break
        else:
            s = [y, p.h, PAD]
            shelves.append(s)
            y += p.h + PAD * 2
            if y - PAD > SIZE:
                raise SystemExit("the sheet is full at " + p.name)
        where[p.name] = (s[2], s[0])
        s[2] += p.w + PAD * 2
    print("used %d of %d rows" % (y - PAD, SIZE))
    return where


def lay(sheet, a, x, y):
    """Put a strip down with its edges carried out into the padding, so a
    far-off (mipmapped) part never picks up its neighbour."""
    h, w = a.shape[:2]
    sheet[y - PAD:y + h + PAD, x - PAD:x + w + PAD] = np.pad(a, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge")


def main():
    face = np.concatenate([head(), head("head_f", 0.5)])
    body()
    for kind in ("fibre", "leather", "cloth"):
        tunic(kind)
    shoes()
    trade()
    lock()
    strands()
    where = pack()
    out = ROOT / "assets/textures/player"
    out.mkdir(parents=True, exist_ok=True)
    sheet = np.full((SIZE, SIZE, 3), 0.5, np.float32)
    for p in PARTS:
        # The shader multiplies in linear light.
        lay(sheet, np.clip(np.clip(p.a, 0, 1.36) ** 2.2 * 0.5, 0, 1), *where[p.name])
    Image.fromarray(np.round(sheet * 255).astype(np.uint8)).save(out / "player_sheet.png")
    Image.fromarray(np.round(face * 255).astype(np.uint8)).save(out / "player_face.png")
    data = {"_note": "Where each part of the body and clothes lies on assets/textures/player/player_sheet.png, "
                     "written by tools/players/player_sheet_art.py: [x, y, front width, side width, height] in texels of 1/128 m.",
            "size": SIZE, "parts": {p.name: [*where[p.name], p.wf, p.ws, p.h] for p in sorted(PARTS, key=lambda q: q.name)}}
    text = json.dumps(data, indent="\t")
    text = re.sub(r"\[\s+([\d,\s]+?)\s+\]", lambda m: "[" + re.sub(r"\s+", " ", m.group(1)) + "]", text)
    (ROOT / "data/player_sheet.json").write_text(text + "\n")


if __name__ == "__main__":
    main()
