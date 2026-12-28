#!/usr/bin/env python3
"""The shapes of the rigged people: both bodies, every garment, the heads,
hair and beards, as skinned pieces on one skeleton (Block, 2026-12-28,
question 114501: "Rebuild everyone now").

Writes people_shapes.json, which make_people.js turns into Blockbench projects
(people_male.bbmodel, people_female.bbmodel) and .glb files. Run from the
repository root: python3 tools/players/rig/people_shapes.py

Measures are metres. A bone's own space is the joint's in PlayerModel (y up,
+z the face's side, +x the person's left). A piece is a list of four-cornered
faces; each corner has a place, a weight per bone and a place on the painted
sheet (data/player_sheet.json, 128 texels a metre). Everything stays flat
sided and chunky.

Sheet places below the picture (v of 1 or more) mean "no paint, the tile
alone": the whole part of v says how dark (1: as it is, 2: 0.8, 3: 0.6).
"""
import json
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SHEET = json.loads((ROOT / "data/player_sheet.json").read_text())
SIZE = float(SHEET["size"])
PX = 128.0
HERE = Path(__file__).resolve().parent

HEAD = (0.242, 0.28, 0.262)     # longer than wide: a cube reads as a doll's head (Block, 2026-12-28)
HY = 0.21                       # the head centre's height on the neck
HF = HEAD[2] * 0.5 + 0.01       # the face's z on the neck
TOP = HY + HEAD[1] * 0.5
KNEE_Y = -0.43
ELBOW_Y = -0.29
HALF = 0.032                    # half the length of a bend


def dims(female):
    return {"pelvis": (0.36, 0.2, 0.2) if female else (0.34, 0.2, 0.2),
            "shoulder_x": 0.23 if female else 0.258, "hip_x": 0.095 if female else 0.09}


def rot(axis, a):
    c, s = math.cos(a), math.sin(a)
    if axis == "x":
        return [[1, 0, 0], [0, c, -s], [0, s, c]]
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


def mul(m, v):
    return tuple(sum(m[i][k] * v[k] for k in range(3)) for i in range(3))


def mm(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


ONE = rot("x", 0.0)


class Rig:
    """The bones: name -> (parent, place on the parent, turn about x and z)."""

    def __init__(self, female):
        d = dims(female)
        self.female = female
        self.bones = {"hips": ("", (0, 0.94, 0), 0, 0), "torso": ("hips", (0, 0, 0), 0, 0), "neck": ("torso", (0, 0.46, 0), 0, 0)}
        for s, sx in (("l", 1), ("r", -1)):
            self.bones["shoulder_" + s] = ("torso", (sx * d["shoulder_x"], 0.42, 0), 0, sx * 0.03)
            self.bones["elbow_" + s] = ("shoulder_" + s, (0, ELBOW_Y, 0), -0.08, 0)
            self.bones["hip_" + s] = ("hips", (sx * d["hip_x"], -0.03, 0), 0, 0)
            self.bones["knee_" + s] = ("hip_" + s, (0, KNEE_Y, 0), 0, 0)
        # Cloth over the legs hangs on bones of its own (PeopleSkeleton turns
        # them): the front goes up with a raised thigh and hangs when the leg
        # goes back, the back the other way round; "back" is a cloak's, one
        # sheet pushed out by whichever leg is further behind.
        for s, sx in (("l", 1), ("r", -1)):
            for n in ("front_", "back_"):
                self.bones[n + s] = ("hips", (sx * d["hip_x"], -0.03, 0), 0, 0)
        self.bones["back"] = ("hips", (0, -0.03, 0), 0, 0)
        self.world = {}
        for n, (p, at, rx, rz) in self.bones.items():
            m = rot("x", rx) if rx else rot("z", rz)
            if p:
                pm, pt = self.world[p]
                o = mul(pm, at)
                self.world[n] = (mm(pm, m), tuple(o[i] + pt[i] for i in range(3)))
            else:
                self.world[n] = (m, at)

    def out(self, bone, v):
        m, t = self.world[bone]
        r = mul(m, v)
        return tuple(r[i] + t[i] for i in range(3))


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def tidy(w):
    w = {k: v for k, v in w.items() if v > 0.004}
    s = sum(w.values())
    return {k: round(v / s, 4) for k, v in w.items()}


class Piece:
    """One layer: faces by slot (what it is made of)."""

    def __init__(self, rig, name):
        self.rig, self.name, self.faces = rig, name, []
        self.rng = random.Random(name)

    def quad(self, slot, pts, uvs):
        """pts: (place in the world, weights), clockwise from the top left
        seen from outside; the same corner twice makes a triangle."""
        out = []
        for (p, w), uv in zip(pts, uvs):
            if any(max(abs(p[i] - q[0][i]) for i in range(3)) < 1e-6 for q in out):
                continue
            out.append((p, tidy(w), uv))
        if len(out) >= 3:
            self.faces.append((slot, out))

    # --- stacks of rectangles -------------------------------------------------

    def stack(self, slot, region, frame, rows, right=False, weights=None, y0=None, cols=None, caps=(True, True), grow=0.0):
        """Rectangles joined by flat sides, top down: rows of (y, width, depth,
        z). weights: per row, a dict or a function of the corner (default: the
        frame's bone). cols: extra corners on the front and back, as x."""
        self.chain(slot, [(region, frame, rows, weights)], right, y0, cols, caps)

    def chain(self, slot, segs, right=False, y0=None, cols=None, caps=(True, True)):
        """Stacks one after the other as one surface, a limb with its bends."""
        rings = []
        for region, frame, rows, weights in segs:
            # A limb below its bend starts at the joint on the sheet.
            top = y0 if y0 is not None else 0.0 if rows[0][0] == -HALF else rows[0][0]
            for k, row in enumerate(rows):
                y, w, d = row[0], row[1] * 0.5, row[2] * 0.5
                z = row[3] if len(row) > 3 else 0.0
                xs = [-w, w] if cols is None else [-w, *cols, w]
                lift = [0.0] * len(xs)
                if len(row) > 4:   # a front that isn't flat: (how far across, how far out)
                    xs, lift = [t * w for t, _ in row[4]], [o for _, o in row[4]]
                ring = [((x, y, z + d + o), (x + w) / (2 * w)) for x, o in zip(xs, lift)] + [((x, y, z - d), (w - x) / (2 * w)) for x in reversed(xs)]
                wt = weights[k] if isinstance(weights, list) else weights
                pts = []
                for c, _ in ring:
                    pw = {frame: 1.0} if wt is None else (wt(c) if callable(wt) else wt)
                    pts.append((self.rig.out(frame, c), pw))
                rings.append((region, (top - y) * PX, pts, [f for _, f in ring], len(xs)))
        for a, b in zip(rings, rings[1:]):
            region, va, pa, fa, n = a
            vb = b[1] if b[0] == region else va + self.gap(pa, b[2])
            m = len(pa)
            for i in range(m):
                j = (i + 1) % m
                ua, ub = self.strip(region, i, n, fa, right)
                self.quad(slot, [pa[i], pa[j], b[2][j], b[2][i]],
                          [self.at(region, ua, va), self.at(region, ub, va), self.at(region, ub, vb), self.at(region, ua, vb)])
        for which, ring in ((0, rings[0]), (1, rings[-1])):
            if caps[which]:
                self.cap(slot, ring, which == 0)

    @staticmethod
    def gap(pa, pb):
        return PX * max(sum(p[0][1] for p in pa) / len(pa) - sum(p[0][1] for p in pb) / len(pb), 0.0)

    @staticmethod
    def strip(region, i, n, f, right):
        """How far along the sheet's strip (front, outer side, back, inner
        side) face i of a ring starts and ends."""
        r = SHEET["parts"].get(region)
        wf, ws = (r[2], r[3]) if r else (40.0, 24.0)
        starts = [0.0, wf, wf + ws, 2 * wf + ws]
        if i < n - 1:
            face, a, b = 0, f[i], f[i + 1]
        elif i == n - 1:
            face, a, b = 1, 0.0, 1.0
        elif i < 2 * n - 1:
            face, a, b = 2, f[i], f[i + 1]
        else:
            face, a, b = 3, 0.0, 1.0
        width = ws if face in (1, 3) else wf
        if right:   # a right limb runs it the other way, so its outer side is -x
            face = [0, 3, 2, 1][face]
            a, b = 1.0 - a, 1.0 - b
        return starts[face] + a * width, starts[face] + b * width

    def at(self, region, u, v):
        r = SHEET["parts"].get(region)
        if r is None:
            return ((u + 8.0) / SIZE, (SIZE + 4.0 + v) / SIZE)
        return ((r[0] + max(0.02, min(2.0 * (r[2] + r[3]) - 0.02, u))) / SIZE, (r[1] + max(0.02, min(r[4] - 0.02, v))) / SIZE)

    def cap(self, slot, ring, top):
        _, _, p, _, n = ring
        band = 1 if top else 3
        rows = list(zip(p[:n], reversed(p[n:])))   # front and back corner at each x
        for (f0, b0), (f1, b1) in zip(rows, rows[1:]):
            q = [b0, b1, f1, f0] if top else [f0, f1, b1, b0]
            self.quad(slot, q, [self.plain(c[0][0], c[0][2], band) for c in q])

    @staticmethod
    def plain(a, b, band):
        """The tile alone, laid by two of the corner's measures."""
        return ((a + 1.0) * PX / SIZE, band + ((b + 1.0) * PX) / SIZE)

    # --- boxes ----------------------------------------------------------------

    def box(self, slot, frame, c, size, taper=1.0, dark=1, weights=None, turn=None, rows=1):
        """A box about c. taper narrows its foot. weights: a dict or a function
        of a corner in the frame's space. turn: a 3x3 about its centre. rows
        cuts it across, for long pieces that bend."""
        hx, hy, hz = (s * 0.5 for s in size)
        lv = []
        for k in range(rows + 1):
            t = k / rows
            s = 1.0 + (taper - 1.0) * t
            y = hy - 2 * hy * t
            ring = []
            for x, z in ((-hx, hz), (hx, hz), (hx, -hz), (-hx, -hz)):
                q = (x * s, y, z * s)
                q = mul(turn, q) if turn else q
                q = tuple(q[i] + c[i] for i in range(3))
                w = {frame: 1.0} if weights is None else (weights(q) if callable(weights) else weights)
                ring.append((self.rig.out(frame, q), w))
            lv.append(ring)
        lock = SHEET["parts"].get("strands" if slot == "hair" else "lock")
        shaded = lock is not None and dark == 1 and size[1] > 0.045 and size[1] * PX <= lock[4] - 1 and max(size[0], size[2]) * PX <= 2 * (lock[2] + lock[3]) - 1
        for i in range(4):
            j = (i + 1) % 4
            wide = (size[0] if i % 2 == 0 else size[2]) * PX
            if shaded:
                off = self.rng.uniform(0.0, 2 * (lock[2] + lock[3]) - 0.5 - wide)
            else:
                off = self.rng.randrange(0, 64) + 0.01
            for k in range(rows):
                va, vb = 2 * hy * PX * k / rows, 2 * hy * PX * (k + 1) / rows
                if shaded:
                    uv = [((lock[0] + off + u) / SIZE, (lock[1] + max(0.02, v)) / SIZE) for u, v in ((0.0, va), (wide, va), (wide, vb), (0.0, vb))]
                else:
                    band = dark if k < rows * 0.7 or rows == 1 else dark + 0
                    uv = [((off + u) / SIZE, band + (4.01 + v) / SIZE) for u, v in ((0.0, va), (wide, va), (wide, vb), (0.0, vb))]
                a, b = lv[k], lv[k + 1]
                self.quad(slot, [a[i], a[j], b[j], b[i]], uv)
        for ring, q, band in ((lv[0], (3, 2, 1, 0), dark), (lv[-1], (0, 1, 2, 3), min(3, dark + 2))):
            w, d = size[0] * PX, size[2] * PX
            c4 = [(0, 0), (w, 0), (w, d), (0, d)]
            self.quad(slot, [ring[i] for i in q], [((8.01 + u) / SIZE, band + (4.01 + v) / SIZE) for u, v in c4])

    def repaint(self, start, where):
        """Lay the faces from start on over another part of the sheet."""
        self.faces[start:] = [(slot, [(c, w, where(c)) for c, w, _ in out]) for slot, out in self.faces[start:]]

    def strap(self, slot, frame, a, b, w, t, weights=None):
        """A flat strap from a to b, w wide and t thick."""
        d = [b[i] - a[i] for i in range(3)]
        ln = math.sqrt(sum(x * x for x in d))
        y = [x / ln for x in d]
        ref = (0, 0, -1) if abs(y[2]) < 0.9 else (1, 0, 0)
        x = [y[1] * ref[2] - y[2] * ref[1], y[2] * ref[0] - y[0] * ref[2], y[0] * ref[1] - y[1] * ref[0]]
        n = math.sqrt(sum(q * q for q in x))
        x = [q / n for q in x]
        if x[0] < 0:
            x = [-q for q in x]
        z = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]
        m = [[x[i], y[i], z[i]] for i in range(3)]
        self.box(slot, frame, tuple((a[i] + b[i]) * 0.5 for i in range(3)), (w, ln, t), weights=weights, turn=m)

    def fringe(self, slot, frame, a, b, out, lo, hi, seed, w=0.045, t=0.03, weights=None):
        """Tufts hanging from a line a to b, standing out along out."""
        rng = random.Random(seed)
        ln = math.dist(a, b)
        n = max(1, math.ceil(ln / (w * 0.8)))
        along = [(b[i] - a[i]) / ln for i in range(3)]
        for i in range(n + 1):
            k = i / n
            h = rng.uniform(lo, hi)
            ww, tt = w * rng.uniform(0.75, 1.2), t * rng.uniform(0.8, 1.3)
            sx = max(0.02, abs(along[0]) * ww + abs(out[0]) * tt)
            sz = max(0.02, abs(along[2]) * ww + abs(out[2]) * tt)
            j, dy = rng.uniform(0.0, t * 0.6), rng.uniform(-0.012, 0.012)
            c = [a[q] + (b[q] - a[q]) * k + out[q] * (tt * 0.5 + j) for q in range(3)]
            c[1] += -h * 0.5 + 0.02 + dy
            self.box(slot, frame, tuple(c), (sx, h, sz), 0.55, weights=weights, rows=2 if h > 0.3 else 1)

    def tufts(self, slot, frame, c, hx, hz, lo, hi, seed, w=0.04, t=0.028, weights=None):
        """A ring of tufts round a rectangle."""
        x, y, z = c
        self.fringe(slot, frame, (x - hx, y, z + hz), (x + hx, y, z + hz), (0, 0, 1), lo, hi, seed, w, t, weights)
        self.fringe(slot, frame, (x - hx, y, z - hz), (x + hx, y, z - hz), (0, 0, -1), lo, hi, seed + 1, w, t, weights)
        self.fringe(slot, frame, (x + hx, y, z - hz), (x + hx, y, z + hz), (1, 0, 0), lo, hi, seed + 2, w, t, weights)
        self.fringe(slot, frame, (x - hx, y, z - hz), (x - hx, y, z + hz), (-1, 0, 0), lo, hi, seed + 3, w, t, weights)


# --- how cloth follows the body ---------------------------------------------------

def leg_share(x, narrow=0.03):
    """How much of a corner's leg weight is the left leg's (x above 0)."""
    return smooth(-narrow, narrow, x)


def legs_w(c, t, narrow=0.03):
    """t of a corner on the cloth's leg bones, the rest on the hips."""
    l, f = leg_share(c[0], narrow), smooth(-0.06, 0.06, c[2])
    return {"hips": 1.0 - t, "front_l": t * f * l, "front_r": t * f * (1.0 - l), "back_l": t * (1.0 - f) * l, "back_r": t * (1.0 - f) * (1.0 - l)}


def skirt_w(c):
    """A skirt from the hips down (hips space): it turns with the legs, so a
    raised thigh lifts it and never comes through."""
    return legs_w(c, smooth(0.075, -0.02, c[1]))


def cloak_w(c):
    """A cloak or cape hung from the shoulders (torso space): the back bends
    with the waist and is pushed out by a leg behind, the front below it gives
    way to the legs, and what lies over the upper arms lifts a little with
    them."""
    x, y, z = c
    arm = 0.55 * smooth(0.2, 0.3, abs(x)) * smooth(0.12, 0.3, y) * smooth(-0.13, -0.05, z)   # not the sheet down the back
    waist = smooth(0.24, -0.02, y)
    w = legs_w(c, smooth(0.075, -0.02, y))
    w["back"] = w.pop("back_l") + w.pop("back_r")
    rest = 1.0 - arm
    w = {k: v * rest * waist for k, v in w.items()}
    w["torso"] = rest * (1.0 - waist)
    w["shoulder_l" if x > 0 else "shoulder_r"] = arm
    return w


def hang_w(top, low, share):
    """Long hair and beards (neck space): the ends rest on the chest and back."""
    def f(c):
        t = share * smooth(top, low, c[1])
        return {"neck": 1.0 - t, "torso": t}
    return f


WAIST = [{"torso": 0.5, "hips": 0.5}]
SIDES = (("l", 1.0), ("r", -1.0))


# --- bodies -----------------------------------------------------------------------

def body(rig):
    f = rig.female
    p = Piece(rig, "body")
    pw = dims(f)["pelvis"][0]
    chest = [(0.485, 0.25, 0.14), (0.44, 0.335, 0.18), (0.345, 0.345, 0.235, 0.0205), (0.265, 0.325, 0.23, 0.0195), (0.17, 0.288, 0.175), (0.05, 0.322, 0.184)] if f else \
            [(0.485, 0.28, 0.14), (0.44, 0.385, 0.19), (0.33, 0.4, 0.22), (0.16, 0.34, 0.2), (0.05, 0.322, 0.19)]
    cw = [None] * (len(chest) - 1) + WAIST
    p.chain("skin", [("chest", "torso", chest, cw), ("pelvis", "hips", [(0.0, pw, 0.2), (-0.06, pw, 0.2), (-0.11, pw - 0.01, 0.195)], None)])
    p.stack("skin", "neck", "neck", [(0.09, 0.115, 0.115), (0.02, 0.122, 0.12), (-0.02, 0.15, 0.13)], weights=[None, None, {"neck": 0.4, "torso": 0.6}])
    for sx in (-1.0, 1.0):
        p.box("skin", "neck", (sx * (HEAD[0] * 0.5 + 0.009), HY - 0.005, 0.0), (0.024, 0.065, 0.045))   # ears
    for s, sx in SIDES:
        r = s == "r"
        sh, el, hp, kn = "shoulder_" + s, "elbow_" + s, "hip_" + s, "knee_" + s
        p.chain("skin", [
            ("upper_arm", sh, [(0.042, 0.082, 0.085), (0.008, 0.118, 0.122), (-0.1, 0.116, 0.118), (ELBOW_Y + HALF, 0.097, 0.101)], None),
            ("forearm", el, [(-HALF, 0.1, 0.103), (-0.08, 0.106, 0.106), (-0.268, 0.074, 0.076)], None),
            ("hand", el, [(-0.274, 0.071, 0.077), (-0.3, 0.078, 0.092, 0.003), (-0.345, 0.074, 0.086, 0.004), (-0.375, 0.052, 0.07, 0.006)], None)], r)
        p.box("skin", el, (-sx * 0.014, -0.303, 0.054), (0.032, 0.056, 0.026))   # thumb
        p.chain("skin", [
            ("thigh", hp, [(0.02, 0.15, 0.168), (-0.07, 0.162, 0.17), (-0.26, 0.142, 0.148), (KNEE_Y + HALF, 0.12, 0.128)], None),
            ("shin", kn, [(-HALF, 0.122, 0.13), (-0.1, 0.132, 0.142, -0.008), (-0.28, 0.1, 0.106, -0.002), (-0.385, 0.094, 0.102)], None),
            ("foot", kn, [(-0.392, 0.1, 0.116, 0.004), (-0.428, 0.136, 0.215, 0.022), (-0.48, 0.146, 0.25, 0.035)], None)], r)
    return p


def loincloth(rig):
    p = Piece(rig, "loincloth")
    w, _, d = dims(rig.female)["pelvis"]
    p.box("trim", "hips", (0, 0.03, 0), (w + 0.014, 0.07, d + 0.014))
    flap = lambda c: legs_w(c, 0.7 * smooth(0.0, -0.1, c[1]), 0.3)
    p.box("trim", "hips", (0, -0.07, d * 0.5 + 0.014), (w * 0.55, 0.15, 0.014), weights=flap, rows=3)
    p.box("trim", "hips", (0, -0.06, -d * 0.5 - 0.014), (w * 0.55, 0.13, 0.014), weights=flap, rows=3)
    return p


def bra(rig, straps):
    p = Piece(rig, "bra" if straps else "bra_band")
    p.stack("trim", "", "torso", [(0.37, 0.352, 0.238, 0.02), (0.345, 0.357, 0.248, 0.0205), (0.255, 0.334, 0.236, 0.018)])
    if straps:
        for sx in (-1.0, 1.0):
            p.strap("trim", "torso", (sx * 0.1, 0.36, 0.13), (sx * 0.11, 0.487, 0.0), 0.03, 0.012)
            p.strap("trim", "torso", (sx * 0.11, 0.487, 0.0), (sx * 0.1, 0.36, -0.1), 0.03, 0.012)
    return p


# --- tunics and leggings ------------------------------------------------------------

def tunic(rig, name, kind, long_sleeves):
    f = rig.female
    p = Piece(rig, name)
    rows = [(0.49, 0.28, 0.16), (0.45, 0.355, 0.205), (0.355, 0.366, 0.262, 0.0195), (0.255, 0.348, 0.258, 0.0185), (0.17, 0.318, 0.215, 0.004), (0.03, 0.345, 0.224)] if f else \
           [(0.49, 0.3, 0.165), (0.45, 0.4, 0.215), (0.35, 0.422, 0.245), (0.16, 0.368, 0.24), (0.03, 0.35, 0.23)]
    p.stack("cloth", "tunic_" + kind, "torso", rows, weights=[None] * (len(rows) - 1) + [{"torso": 0.4, "hips": 0.6}], caps=(True, False))
    pw = dims(f)["pelvis"][0]
    # Down to the hips the skirt keeps the waist's cut, then it turns with
    # the legs; four corners across the front and back, one pair a leg.
    p.stack("cloth", "skirt_" + kind, "hips", [(0.09, pw + 0.012, 0.234), (0.07, pw + 0.014, 0.238), (0.03, pw + 0.05, 0.252), (-0.03, pw + 0.064, 0.264), (-0.08, pw + 0.07, 0.27),
            (-0.14, pw + 0.076, 0.276), (-0.21, pw + 0.085, 0.288), (-0.28, pw + 0.104, 0.302)],
            weights=[{"hips": 0.6, "torso": 0.4}, {"hips": 0.8, "torso": 0.2}] + [skirt_w] * 6, cols=[-0.022, 0.022], caps=(False, True))
    for s, _ in SIDES:
        r = s == "r"
        sh, el = "shoulder_" + s, "elbow_" + s
        if long_sleeves:
            p.chain("cloth", [("sleeve_" + kind, sh, [(0.05, 0.096, 0.105), (0.01, 0.138, 0.144), (-0.1, 0.136, 0.138), (ELBOW_Y + HALF, 0.117, 0.123)], None),
                              ("cuff_" + kind, el, [(-HALF, 0.119, 0.124), (-0.06, 0.122, 0.126), (-0.21, 0.102, 0.104), (-0.245, 0.112, 0.114)], None)], r)
        else:
            p.stack("cloth", "short_sleeve_" + kind, sh, [(0.05, 0.096, 0.105), (0.01, 0.14, 0.146), (-0.1, 0.142, 0.146), (-0.188, 0.148, 0.152)], r)
    return p


def waist(female, over=0.02):
    return dims(female)["pelvis"][0] + 0.014 + over, 0.238 + over


def tie(rig, name, slot, over, h):
    """A band round a tunic's waist."""
    p = Piece(rig, name)
    x, z = waist(rig.female, over)
    p.box(slot, "hips", (0, 0.08, 0), (x, h, z), weights={"hips": 0.7, "torso": 0.3})
    return p


def tie_cloth(rig):
    p = tie(rig, "tie_cloth", "braid", 0.026, 0.036)
    x, z = waist(rig.female, 0.026)
    w = {"hips": 0.7, "torso": 0.3}
    for i in range(7):
        p.box("knot", "hips", (x * (-0.42 + 0.14 * i), 0.08 + (0.006 if i % 2 else -0.006), z * 0.5 + 0.003), (0.022, 0.012, 0.006), weights=w)
    p.strap("braid", "hips", (x * 0.18, 0.07, z * 0.5 + 0.008), (x * 0.18, -0.07, z * 0.5 + 0.026), 0.024, 0.012,
            weights=lambda c: skirt_w(c) if c[1] < 0.0 else w)
    return p


def leggings(rig, kind):
    p = Piece(rig, "leggings_" + kind)
    pw = dims(rig.female)["pelvis"][0]
    p.stack("cloth", "", "hips", [(0.08, pw + 0.005, 0.212), (0.0, pw + 0.022, 0.222), (-0.115, pw + 0.02, 0.222)])
    for s, _ in SIDES:
        r = s == "r"
        hp, kn = "hip_" + s, "knee_" + s
        p.chain("cloth", [("trouser_" + kind, hp, [(0.025, 0.166, 0.188), (-0.08, 0.182, 0.194), (-0.28, 0.166, 0.174), (KNEE_Y + HALF, 0.149, 0.158)], None),
                          ("shin_" + kind, kn, [(-HALF, 0.152, 0.162, -0.002), (-0.07, 0.158, 0.17, -0.004), (-0.13, 0.15, 0.162, -0.006), (-0.32, 0.12, 0.126), (-0.375, 0.126, 0.132)], None)], r)
        p.box("band", kn, (0, -0.068, -0.004), (0.168, 0.026, 0.18))   # a turned band below the knee
    if kind == "cloth":
        p.box("cord", "hips", (0, 0.065, dims(rig.female)["pelvis"][2] * 0.5 + 0.01), (0.05, 0.012, 0.008))   # drawstring
    return p


# --- what the classes wear over their tunics ------------------------------------------

def over_w(c):
    """Collars, short capes and mantles: they lift a little with the arms."""
    arm = 0.35 * smooth(0.16, 0.25, abs(c[0])) * smooth(0.2, 0.36, c[1])
    return {"torso": 1.0 - arm, "shoulder_l" if c[0] > 0 else "shoulder_r": arm}


def trade(rig, which):
    p = Piece(rig, "over_" + which)
    front = 0.1525 if rig.female else 0.1225
    if which == "collar":
        p.box("over", "torso", (0, 0.475, -0.005), (0.3, 0.05, 0.27))
    elif which == "grass":
        p.box("over", "torso", (0, 0.45, -0.01), (0.5, 0.07, 0.29), weights=over_w)
        p.box("over", "torso", (0, 0.3, -0.14), (0.46, 0.3, 0.035), weights=over_w, rows=2)
    elif which == "mantle":
        p.box("over", "torso", (0, 0.46, -0.005), (0.5, 0.06, 0.29), weights=over_w)
        p.box("over", "torso", (0, 0.39, front + 0.013), (0.32, 0.1, 0.018))
    elif which == "fleece":
        p.box("over", "torso", (0, 0.26, -0.138), (0.45, 0.42, 0.035), weights=over_w, rows=2)
        p.box("over", "torso", (0, 0.47, -0.005), (0.46, 0.04, 0.27), weights=over_w)
        for sx in (-1.0, 1.0):
            p.box("over", "torso", (sx * 0.14, 0.26, front + 0.014), (0.14, 0.42, 0.03), weights=over_w, rows=2)
    elif which == "strap":
        p.box("over", "torso", (0.09, 0.27, front + 0.011), (0.05, 0.42, 0.014))
        p.box("over", "torso", (0.09, 0.27, -0.137), (0.05, 0.42, 0.014))
        p.box("over", "torso", (0.09, 0.47, -0.005), (0.05, 0.016, 0.27))
        p.box("over", "hips", (-0.1, -0.03, 0.14 + 0.02), (0.07, 0.08, 0.03), weights=skirt_w)   # tool pouch
    elif which == "apron":
        wz = waist(rig.female, 0.0)[1] * 0.5
        p.stack("over", "apron_top", "torso", [(0.42, 0.24, 0.014, front + 0.004), (0.34, 0.29, 0.014, front + 0.009), (0.07, 0.29, 0.014, wz + 0.006)],
                weights=[None, None, {"hips": 0.7, "torso": 0.3}])
        rows = [(0.07, 0.29, 0.014, wz + 0.006), (0.02, 0.292, 0.014, wz + 0.013), (-0.03, 0.294, 0.014, 0.139), (-0.08, 0.296, 0.014, 0.143), (-0.14, 0.298, 0.014, 0.147), (-0.21, 0.3, 0.014, 0.153)]
        p.stack("over", "apron_low", "hips", rows, weights=[{"hips": 0.8, "torso": 0.2}] + [skirt_w] * 5, cols=[-0.022, 0.022])
        for sx in (-1.0, 1.0):
            p.strap("cord", "torso", (sx * 0.1, 0.41, front + 0.006), (sx * 0.085, 0.497, 0.03), 0.02, 0.01)
    return p


# --- armour (Kyle, 2026-12-28; docs/design/weapons.md) ----------------------------------

def across(rows, y):
    """Width, depth and z of a stack at a height."""
    for a, b in zip(rows, rows[1:]):
        if a[0] >= y >= b[0]:
            t = (a[0] - y) / (a[0] - b[0])
            a, b = (tuple(r) + (0.0,) * (4 - len(r)) for r in (a, b))
            return tuple(a[i] + (b[i] - a[i]) * t for i in (1, 2, 3))
    raise ValueError(y)


def padded_tunic(rig):
    """A thick cloth tunic to the thigh, quilted in squares, with a stiff
    collar and a rope belt."""
    f = rig.female
    p = Piece(rig, "tunic_padded")
    rows = [(0.485, 0.3, 0.19), (0.45, 0.375, 0.24), (0.355, 0.39, 0.29, 0.02), (0.255, 0.38, 0.284, 0.018), (0.17, 0.356, 0.25, 0.004), (0.03, 0.376, 0.256)] if f else \
           [(0.485, 0.32, 0.19), (0.45, 0.42, 0.25), (0.35, 0.444, 0.276), (0.16, 0.402, 0.27), (0.03, 0.384, 0.262)]
    p.stack("cloth", "tunic_cloth", "torso", rows, weights=[None] * (len(rows) - 1) + [{"torso": 0.4, "hips": 0.6}], caps=(True, False))
    p.box("cloth", "torso", (0, 0.5, 0), (0.2, 0.05, 0.17))   # collar
    band = lambda frame, at, y, **kw: p.stack("seam", "", frame, [(y + h, w + 0.007, d + 0.007, z) for h in (0.005, -0.005) for w, d, z in [across(at, y + h)]], **kw)
    for y in (0.43, 0.34, 0.25, 0.16):   # rows round the chest
        band("torso", rows, y)
    for i in range(4):   # and up it, front and back
        x = (i - 1.5) * rows[-1][1] * 0.27
        for a, b in zip(rows[1:], rows[2:]):
            for side in (1.0, -1.0):
                (_, da, za), (_, db, zb) = across(rows, a[0]), across(rows, b[0])
                p.strap("seam", "torso", (x, a[0], za + side * (da * 0.5 + 0.001)), (x, b[0], zb + side * (db * 0.5 + 0.001)), 0.01, 0.006)
    pw = dims(f)["pelvis"][0]
    skirt = [(0.09, pw + 0.04, 0.258), (0.07, pw + 0.042, 0.262), (0.03, pw + 0.066, 0.272), (-0.03, pw + 0.08, 0.284), (-0.08, pw + 0.086, 0.29),
             (-0.14, pw + 0.092, 0.296), (-0.21, pw + 0.1, 0.306), (-0.28, pw + 0.116, 0.318)]
    p.stack("cloth", "skirt_cloth", "hips", skirt, weights=[{"hips": 0.6, "torso": 0.4}, {"hips": 0.8, "torso": 0.2}] + [skirt_w] * 6, cols=[-0.022, 0.022], caps=(False, True))
    for y in (-0.085, -0.175):
        band("hips", skirt, y, weights=skirt_w, cols=[-0.022, 0.022])
    p.box("cord", "hips", (0, 0.08, 0), (pw + 0.07, 0.03, 0.29), weights={"hips": 0.7, "torso": 0.3})   # rope belt
    for s, _ in SIDES:
        p.chain("cloth", [("sleeve_cloth", "shoulder_" + s, [(0.05, 0.11, 0.118), (0.01, 0.15, 0.156), (-0.1, 0.148, 0.15), (ELBOW_Y + HALF, 0.129, 0.135)], None),
                          ("cuff_cloth", "elbow_" + s, [(-HALF, 0.131, 0.136), (-0.06, 0.134, 0.138), (-0.21, 0.112, 0.114), (-0.245, 0.12, 0.122)], None)], s == "r")
    return p


def hide_armour(rig):
    """A stiff leather coat over whatever shirt is worn, rows of overlapping
    hide plates on chest and back, and shoulder pieces."""
    f = rig.female
    p = Piece(rig, "armour_hide")
    rows = [(0.49, 0.33, 0.21), (0.45, 0.41, 0.27), (0.355, 0.42, 0.325, 0.018), (0.255, 0.412, 0.318, 0.016), (0.17, 0.424, 0.29, 0.005), (0.05, 0.446, 0.302)] if f else \
           [(0.49, 0.35, 0.21), (0.45, 0.45, 0.275), (0.35, 0.468, 0.302), (0.16, 0.44, 0.294), (0.05, 0.42, 0.29)]
    low = [rows[-1], (0.02, rows[-1][1] + 0.016, 0.306), (-0.04, rows[-1][1] + 0.03, 0.314), (-0.1, rows[-1][1] + 0.038, 0.322)]

    def coat_w(c):   # (torso and hips share a place)
        t = smooth(0.14, 0.03, c[1])
        w = {k: v * t for k, v in skirt_w(c).items()}
        w["torso"] = 1.0 - t
        return w

    p.stack("hide", "tunic_leather", "torso", rows, weights=coat_w, cols=[-0.022, 0.022], caps=(True, False))
    p.stack("hide", "skirt_leather", "torso", low, weights=coat_w, cols=[-0.022, 0.022], caps=(False, True))
    whole = rows + low[1:]
    for row in range(5):
        y = 0.4 - 0.105 * row
        for i in range(4):
            for side in (1.0, -1.0):
                at = y - (0.008 if (i + row) % 2 == 0 else 0.0)
                (wa, da, za), (wb, db, zb) = across(whole, at + 0.046), across(whole, at - 0.046)
                x = (i - 1.5) * min(wa, wb) * 0.245
                a, b = (x, at + 0.046, za + side * (da * 0.5 + 0.006)), (x, at - 0.046, zb + side * (db * 0.5 + 0.007))
                p.strap("plate", "torso", a, b, min(wa, wb) * 0.225, 0.014, weights=coat_w)
                p.box("cord", "torso", (x, y + 0.036, a[2] * 0.9 + b[2] * 0.1 + side * 0.009), (0.024, 0.01, 0.006), weights=coat_w)
    for s, sx in SIDES:
        sh = "shoulder_" + s
        p.stack("plate", "", sh, [(0.055, 0.12, 0.14, 0.0), (0.03, 0.172, 0.182), (-0.085, 0.18, 0.19)])
        p.stack("hide", "", sh, [(-0.07, 0.164, 0.172), (-0.145, 0.17, 0.178)])
    return p


# --- cloaks and capes -----------------------------------------------------------------

def fur_cloak(rig):
    p = Piece(rig, "cloak_fur")
    a = dict(weights=cloak_w)
    p.box("fur", "torso", (0, 0.0, -0.155), (0.5, 0.92, 0.05), rows=8, **a)
    p.fringe("fur", "torso", (-0.25, -0.43, -0.16), (0.25, -0.43, -0.16), (0, 0, -1), 0.05, 0.13, 11, **a)
    for sx in (-1.0, 1.0):
        p.box("fur", "torso", (sx * 0.255, 0.05, -0.1), (0.04, 0.8, 0.12), rows=7, **a)
        for k in range(3):   # shaggy down the edges, a row of tufts over a row
            p.fringe("fur", "torso", (sx * 0.275, 0.4 - 0.25 * k, -0.15), (sx * 0.275, 0.4 - 0.25 * k, -0.04), (sx, 0, 0), 0.22, 0.34, 21 + int(sx) + k * 5, **a)
    p.box("fur", "torso", (0, 0.49, -0.01), (0.56, 0.08, 0.34), **a)
    p.tufts("fur", "torso", (0, 0.5, -0.01), 0.29, 0.18, 0.1, 0.24, 31, 0.05, 0.034, **a)
    p.tufts("fur", "torso", (0, 0.53, -0.01), 0.24, 0.15, 0.06, 0.15, 41, 0.05, 0.03, **a)
    p.box("thong", "torso", (0, 0.43, 0.195), (0.12, 0.016, 0.014))
    p.box("bone", "torso", (0, 0.425, 0.207), (0.075, 0.02, 0.02))
    return p


def rain_cape(rig, bark):
    p = Piece(rig, "cape_bark" if bark else "cape_grass")
    a = dict(weights=cloak_w)
    t, w0, d0 = 0.022, 0.46, 0.318 if rig.female else 0.29
    for i in range(3):
        top, h = 0.5 - i * 0.29, 0.34
        w, d = w0 + i * 0.03, d0 + i * 0.018
        y, bot = top - h * 0.5, top - h
        p.box("cape", "torso", (0, y, -d * 0.5 + t * 0.5), (w, h, t), rows=4, **a)
        for sx in (-1.0, 1.0):
            p.box("cape", "torso", (sx * (w * 0.5 - t * 0.5), y, 0), (t, h, d - 0.002), rows=4, **a)
            p.box("cape", "torso", (sx * (w * 0.25 + 0.01), y, d * 0.5 - t * 0.5), (w * 0.5 - 0.02, h, t), rows=4, **a)
        if bark:
            for z in (-d * 0.5, d * 0.5):
                p.box("edge", "torso", (0, bot + 0.01, z + math.copysign(0.003, z)), (w + 0.006, 0.02, t + 0.004), **a)
            for sx in (-1.0, 1.0):
                p.box("edge", "torso", (sx * (w * 0.5 + 0.002), bot + 0.01, 0), (t + 0.004, 0.02, d), **a)
                for k in range(2):
                    x = sx * (0.08 + k * 0.14)
                    p.box("edge", "torso", (x, top - 0.05, d * 0.5 + 0.003), (0.026, 0.026, 0.006), **a)
                    p.box("edge", "torso", (x, top - 0.05, -d * 0.5 - 0.003), (0.026, 0.026, 0.006), **a)
        else:
            p.tufts("cape", "torso", (0, bot + 0.012, 0), w * 0.5 + 0.002, d * 0.5 + 0.002, 0.025, 0.05, 50 + i * 7, 0.022, 0.012, **a)
    p.box("cape", "torso", (0, 0.505, 0), (w0, 0.03, d0), **a)
    for sx in (-1.0, 1.0):
        p.box("cape", "torso", (sx * 0.29, 0.495, 0), (0.14, 0.03, 0.17), **a)
        p.box("cape", "torso", (sx * 0.35, 0.4, 0), (0.02, 0.2, 0.17), rows=2, **a)
        for sz in (-1.0, 1.0):
            p.box("cape", "torso", (sx * 0.29, 0.4, sz * 0.075), (0.14, 0.2, 0.02), rows=2, **a)
        if not bark:
            p.tufts("cape", "torso", (sx * 0.29, 0.31, 0), 0.07, 0.085, 0.02, 0.04, 70 + int(sx), 0.022, 0.012, **a)
        p.box("cape", "torso", (sx * 0.1, 0.535, 0), (0.02, 0.04, 0.22))
        p.box("cape", "torso", (sx * 0.065, 0.535, 0.1), (0.09, 0.04, 0.02))
    p.box("cape", "torso", (0, 0.535, -0.1), (0.22, 0.04, 0.02))
    z = d0 * 0.5 + 0.006
    for sx in (-1.0, 1.0):
        p.box("cord", "torso", (sx * 0.03, 0.47, z), (0.04, 0.024, 0.01))
        drop = 0.01 if sx > 0 else 0.0
        p.box("cord", "torso", (sx * 0.012, 0.42 - drop, z), (0.01, 0.08, 0.01))
        p.box("cord", "torso", (sx * 0.014, 0.375 - drop, z), (0.02, 0.018, 0.018))
    p.box("cord", "torso", (0, 0.47, z + 0.003), (0.018, 0.02, 0.016))
    return p


def cloth_cloak(rig):
    p = Piece(rig, "cloak_cloth")
    a = dict(weights=cloak_w)
    p.box("cloth", "torso", (0, 0.03, -0.155), (0.52, 0.94, 0.026), rows=9, **a)
    for sx in (-1.0, 1.0):
        p.box("cloth", "torso", (sx * 0.262, 0.12, -0.08), (0.026, 0.76, 0.16), rows=7, **a)
        p.box("cloth", "torso", (sx * 0.2, 0.505, 0.0), (0.15, 0.03, 0.31), **a)
        p.box("cloth", "torso", (sx * 0.29, 0.4, 0.0), (0.03, 0.22, 0.2), rows=2, **a)
        p.box("trim", "torso", (sx * 0.262, -0.26, -0.08), (0.03, 0.03, 0.164), **a)
    front = 0.155 if rig.female else 0.13
    p.box("cloth", "torso", (-0.1, 0.3, front), (0.2, 0.42, 0.024), rows=3, **a)
    p.box("trim", "torso", (0, -0.435, -0.155), (0.524, 0.03, 0.03), **a)
    p.box("trim", "torso", (0, 0.525, -0.02), (0.3, 0.04, 0.28))
    p.box("trim", "torso", (0.0, 0.3, front + 0.013), (0.02, 0.42, 0.006), rows=3, **a)
    p.box("bone", "torso", (0.14, 0.45, 0.145), (0.09, 0.016, 0.016))
    return p


# --- feet, hands and hat --------------------------------------------------------------

def shoe(p, slot, region, kn, w, l, r):
    p.stack(slot, region, kn, [(-0.385, w * 0.8, l * 0.56, 0.004), (-0.425, w * 0.96, l * 0.88, 0.025), (-0.482, w, l, 0.036)], r)


def lacing(p, slot, kn, ring_y, half):
    for sx in (-1.0, 1.0):
        p.strap(slot, kn, (-sx * half * 0.95, -0.425, 0.112), (sx * half * 0.8, ring_y - 0.004, half + 0.008), 0.022, 0.012)
    p.box(slot, kn, (0, ring_y, 0), (half * 2 + 0.012, 0.022, half * 2 + 0.018))


def shoes(rig, which):
    p = Piece(rig, which)
    for s, _ in SIDES:
        kn, r = "knee_" + s, s == "r"
        if which == "wraps_fibre":
            shoe(p, "cloth", "wrap_foot", kn, 0.162, 0.268, r)
            p.stack("cloth", "wrap_ankle", kn, [(-0.295, 0.138, 0.144), (-0.35, 0.136, 0.142), (-0.42, 0.146, 0.156, 0.002)], r)
            lacing(p, "cord", kn, -0.34, 0.07)
        elif which == "wraps_fur":
            shoe(p, "fur", "fur_foot", kn, 0.18, 0.29, r)
            p.stack("band", "", kn, [(-0.28, 0.158, 0.162), (-0.36, 0.15, 0.154), (-0.41, 0.156, 0.166)])
            p.box("fur", kn, (0, -0.25, 0), (0.178, 0.08, 0.18), 0.94)
            p.tufts("fur", kn, (0, -0.215, 0), 0.086, 0.088, 0.05, 0.1, 52, 0.035, 0.026)
            lacing(p, "cord", kn, -0.335, 0.077)
        else:
            shoe(p, "hide", "shoe_foot", kn, 0.16, 0.268, r)
            p.stack("hide", "shoe_ankle", kn, [(-0.28, 0.146, 0.15), (-0.35, 0.136, 0.142), (-0.42, 0.146, 0.156, 0.002)], r)
            p.box("lace", kn, (0, -0.29, 0), (0.154, 0.028, 0.158))
            lacing(p, "lace", kn, -0.34, 0.07)
    return p


def mitts(rig):
    p = Piece(rig, "mitts")
    for s, _ in SIDES:
        el = "elbow_" + s
        p.stack("fur", "", el, [(-0.25, 0.104, 0.098), (-0.31, 0.116, 0.112, 0.005), (-0.36, 0.106, 0.1, 0.006), (-0.388, 0.08, 0.078, 0.006)])
        p.box("fur", el, (0, -0.29, 0.065), (0.045, 0.065, 0.045))
        p.box("fur", el, (0, -0.225, 0), (0.132, 0.066, 0.132))
        p.box("dark", el, (0, -0.165, 0), (0.126, 0.06, 0.126))
        p.box("hide", el, (0, -0.11, 0), (0.13, 0.06, 0.132))
        p.box("dark", el, (0, -0.06, 0), (0.136, 0.05, 0.136))
        for y in (-0.14, -0.08):
            p.box("cord", el, (0, y, 0), (0.142, 0.016, 0.142))
    return p


def hat(rig):
    p = Piece(rig, "hat_fur")
    p.box("fur", "neck", (0, TOP + 0.01, 0), (HEAD[0] + 0.04, 0.1, HEAD[2] + 0.04))
    p.box("cord", "neck", (0, TOP - 0.035, 0), (HEAD[0] + 0.056, 0.018, HEAD[2] + 0.056))
    p.box("fur", "neck", (0, TOP - 0.072, 0), (HEAD[0] + 0.06, 0.06, HEAD[2] + 0.06))
    return p


# --- heads ------------------------------------------------------------------------------

JAWS = {"average": (0.0, 0.0), "square": (0.011, 0.0), "long": (0.0, 0.028), "pointed": (0.0, 0.0)}
# How far the face stands out of its plane, by height above the head's centre
# (rows) and by how far across it is, from its edge to its middle (columns):
# a brow ridge over sunk eyes, cheekbones, the mouth and the chin.
ACROSS = (1.0, 0.84, 0.62, 0.4, 0.2, 0.0)
RELIEF = (
    (0.14, (-0.02, -0.006, 0.0, 0.001, 0.001, 0.001)),
    (0.115, (-0.02, -0.006, 0.0, 0.001, 0.001, 0.001)),
    (0.058, (-0.018, -0.004, 0.002, 0.003, 0.003, 0.003)),
    (0.043, (-0.017, -0.004, 0.008, 0.009, 0.006, 0.004)),
    (0.031, (-0.018, -0.008, -0.006, -0.006, 0.0, 0.004)),
    (0.008, (-0.018, -0.006, -0.002, -0.003, 0.001, 0.004)),
    (-0.010, (-0.017, -0.003, 0.005, 0.003, 0.001, 0.002)),
    (-0.046, (-0.018, -0.008, -0.002, 0.002, 0.004, 0.005)),
    (-0.067, (-0.019, -0.01, -0.004, 0.003, 0.008, 0.009)),
    (-0.078, (-0.019, -0.01, -0.005, 0.001, 0.005, 0.006)),
    (-0.088, (-0.019, -0.01, -0.005, 0.001, 0.007, 0.009)),
    (-0.098, (-0.019, -0.01, -0.006, -0.003, 0.0, 0.001)),
    (-0.119, (-0.019, -0.008, -0.004, 0.001, 0.007, 0.009)),
    (-0.14, (-0.02, -0.01, -0.006, -0.002, 0.002, 0.003)),
)


def head(rig, jaw):
    """The head; a woman's has less of a brow ridge and a finer jaw."""
    p = Piece(rig, "head_" + jaw)
    x, y, z = HEAD
    foot = -y * 0.5
    shape = [(-foot, x - 0.014, z - 0.02), (-foot - 0.02, x, z), (-0.03, x, z)]
    if jaw == "square":
        shape += [(-0.065, x + 0.012, z), (-0.115, x + 0.006, z - 0.01), (foot, x - 0.02, z - 0.03)]
    elif jaw == "long":
        shape += [(-0.105, x - 0.034, z - 0.03), (foot - 0.028, x - 0.1, z - 0.08)]
    elif jaw == "pointed":
        shape += [(-0.1, x - 0.05, z - 0.03), (foot - 0.012, x - 0.14, z - 0.09)]
    else:
        shape += [(-0.1, x - 0.03, z - 0.02), (foot, x - 0.082, z - 0.06)]
    if rig.female:
        shape = [(a, w - 0.014 * smooth(0.03, 0.14, -a), d) for a, w, d in shape]
    low = shape[-1][0]
    rows = []
    for h, out in RELIEF:
        if rig.female and h in (0.043, 0.031):
            out = [o * (1.0 if i == 0 else 0.55) for i, o in enumerate(out)]
        if h == foot:
            h = low
        elif h < -0.1:
            h += (low - foot) * 0.6
        for (a, aw, ad), (b, bw, bd) in zip(shape, shape[1:]):
            if b <= h <= a:
                k = (a - h) / (a - b)
                w, d = aw + (bw - aw) * k, ad + (bd - ad) * k
                break
        front = [(-t, o) for t, o in zip(ACROSS, out)] + [(t, o) for t, o in reversed(list(zip(ACROSS, out))[:-1])]
        rows.append((HY + h, w, d, 0.01 + (z - d) * 0.5, front))
    p.stack("face", face_of(rig), "neck", rows)
    # Its sides bend, so each half has a facing of its own.
    p.faces = [(slot, half) for slot, c in p.faces for half in ((c[:3], [c[0], c[2], c[3]]) if len(c) > 3 else (c,))]
    return p


def face_of(rig):
    return "head_f" if rig.female else "head"


def on_face(rig, c):
    """The painted face straight behind a place on the neck."""
    r = SHEET["parts"][face_of(rig)]
    return ((r[0] + (0.5 + c[0] / HEAD[0]) * r[2]) / SIZE, (r[1] + (TOP - c[1]) * PX) / SIZE)


def on_side(rig, c):
    """The painted side of the head beside a place on the neck."""
    r = SHEET["parts"][face_of(rig)]
    a = (HF - 0.02 - c[2]) / (HEAD[2] - 0.02)
    u = r[2] + a * r[3] if c[0] > 0 else 2 * (r[2] + r[3]) - a * r[3]
    return ((r[0] + u) / SIZE, (r[1] + (TOP - c[1]) * PX) / SIZE)


# The bridge's width, the tip's, how far the tip stands out, the foot's height,
# the wings' width and a hump on the bridge.
NOSES = {"straight": (0.021, 0.03, 0.031, -0.053, 0.013, 0.0), "small": (0.019, 0.027, 0.023, -0.0525, 0.011, 0.0),
         "broad": (0.026, 0.038, 0.029, -0.054, 0.017, 0.0), "hooked": (0.021, 0.028, 0.036, -0.057, 0.013, 0.009)}
# Height above the eye, thickness, length and slope outward.
BROWS = {"straight": (0.0, 0.0095, 0.058, -0.04), "heavy": (-0.002, 0.014, 0.062, -0.02),
         "arched": (0.003, 0.008, 0.056, 0.1), "thin": (0.001, 0.006, 0.052, -0.02)}


def nose(rig, which):
    """The nose, and the ears: skin that stands out of the painted head."""
    p = Piece(rig, "nose_" + which)
    base = rig.world["neck"][1]
    w0, w1, out, foot, wing, hump = NOSES[which]
    row = lambda y, w, o: (HY + y, w, o + 0.02, HF + (o - 0.02) * 0.5)
    p.stack("skin", "", "neck", [row(0.043, w0 * 0.9, 0.0075), row(0.022, w0 * 0.86, 0.0095 + hump * 0.7), row(-0.002, w0, 0.016 + hump),
                                 row(foot + 0.018, w1, out), row(foot + 0.006, w1 * 0.96, out * 0.94), row(foot, w1 * 0.8, out * 0.66)])
    for sx in (-1.0, 1.0):
        p.box("skin", "neck", (sx * (w1 * 0.5 + wing * 0.2), HY + foot + 0.0125, HF + 0.0035), (wing, 0.019, 0.0255), 0.92)
    p.repaint(0, lambda c: on_face(rig, (c[0], c[1] - base[1], c[2])))
    k = len(p.faces)
    for sx in (-1.0, 1.0):
        a = sx * 0.32
        turn = [[math.cos(a), 0, -math.sin(a)], [0, 1, 0], [math.sin(a), 0, math.cos(a)]]
        p.box("skin", "neck", (sx * (HEAD[0] * 0.5 + 0.004), HY - 0.004, -0.012), (0.014, 0.062, 0.044), 0.72, turn=turn)
    p.repaint(k, lambda c: on_side(rig, (c[0], c[1] - base[1], c[2])))
    return p


def brow(rig, which):
    p = Piece(rig, "brow_" + which)
    up, h, w, a = BROWS[which]
    for sx in (-1.0, 1.0):
        # Two hairs' lengths: thick by the nose, thinning and turning down outside.
        p.box("hair", "neck", (sx * (0.02 + w * 0.28), HY + 0.054 + up, HF + 0.005), (w * 0.56, h, 0.012), turn=rot("z", sx * (0.06 + a)))
        p.box("hair", "neck", (sx * (0.02 + w * 0.74), HY + 0.0545 + up + w * a * 0.4, HF + 0.0035), (w * 0.5, h * 0.72, 0.0112), turn=rot("z", sx * (a - 0.13)))
    return p


def hair(rig, style, hatted=False):
    p = Piece(rig, "hair_" + style + ("_hat" if hatted else ""))
    x, y, z = HEAD
    b = lambda c, s, taper=1.0, slot="hair", **kw: p.box(slot, "neck", c, s, taper, **kw)
    lay = lambda bx, l, w, i, tilt=0.0, top=TOP + 0.004: b((bx, top - i * 0.0007 - l * 0.5, HF - 0.002 + i * 0.0009), (w, l, 0.026), 0.62, turn=rot("z", tilt))
    if style in ("short", "long", "tied", "braids"):
        b((0, TOP + 0.012, 0.01), (x + 0.018, 0.04, z + 0.022))
        b((-0.004, TOP + 0.034, -0.012), (x * 0.84, 0.024, z * 0.82))
        b((0, HY + 0.013, -z * 0.5 + 0.002), (x + 0.018, y * 0.82, 0.04))
        # Locks over the forehead, parted to one side.
        for i, (bx, l, w, t) in enumerate(((-0.106, 0.09, 0.038, 0.04), (-0.08, 0.066, 0.044, 0.1), (-0.047, 0.057, 0.048, 0.16),
                                           (-0.01, 0.048, 0.05, 0.2), (0.036, 0.044, 0.056, -0.12), (0.075, 0.062, 0.046, -0.14), (0.106, 0.094, 0.036, -0.05))):
            if style in ("tied", "braids"):
                l = l * 0.5 + 0.006   # combed back
            lay(bx, l, w, i, t)
        for sx in (-1.0, 1.0):
            if style == "long":
                b((sx * (x * 0.5 + 0.006), HY + 0.05, -0.05), (0.024, y * 0.6, 0.18))
                b((sx * (x * 0.5 + 0.0058), HY + 0.032, 0.056), (0.022, 0.16, 0.064), 0.8)
            else:
                b((sx * (x * 0.5 + 0.004), HY + 0.0805, -0.025), (0.022, 0.112, 0.19))
                b((sx * (x * 0.5 + 0.0037), HY + 0.0, -0.088), (0.02, 0.1, 0.07), 0.9)
                b((sx * (x * 0.5 + 0.001), HY + 0.012, 0.05), (0.012, 0.07, 0.026), 0.6)
    if style in ("cropped", "topknot"):
        b((0, TOP - 0.002, 0.0045), (x + 0.012, 0.036, z + 0.014))
        b((0, TOP + 0.019, -0.008), (x * 0.86, 0.012, z * 0.84))
        b((0, HY + 0.04, -z * 0.5), (x + 0.012, y * 0.6, 0.016))
        for i, (bx, l) in enumerate(((-0.098, 0.034), (-0.06, 0.022), (-0.018, 0.027), (0.024, 0.02), (0.063, 0.026), (0.099, 0.036))):
            lay(bx, l + 0.012, 0.05, i, 0.0, TOP + 0.005)
        for sx in (-1.0, 1.0):
            b((sx * (x * 0.5 + 0.002), HY + 0.082, -0.03), (0.014, 0.086, 0.18))
            b((sx * (x * 0.5 + 0.0017), HY + 0.02, -0.084), (0.012, 0.07, 0.07))
            b((sx * (x * 0.5 + 0.0009), HY + 0.022, 0.05), (0.01, 0.05, 0.024), 0.6)
    if style == "long":
        w = hang_w(HY - 0.1, HY - 0.36, 0.7)
        b((0, HY - 0.2, -0.15), (0.26, 0.34, 0.05), 0.88, weights=w, rows=4)
        for sx in (-1.0, 1.0):
            b((sx * (x * 0.5 + 0.008), HY - 0.06, -0.03), (0.024, 0.2, 0.16), 0.8)
    elif style == "tied":
        back = -z * 0.5 - 0.02
        if not hatted:
            b((0, HY + 0.07, back - 0.03), (0.1, 0.09, 0.07))
        b((0, HY - 0.1, back - 0.012), (0.07, 0.24, 0.045), 0.65, weights=hang_w(HY - 0.05, HY - 0.22, 0.4), rows=3)
        b((0, HY, back - 0.012), (0.08, 0.025, 0.055), slot="cord")
    elif style == "braids":
        w = hang_w(HY - 0.1, HY - 0.42, 0.7)
        for sx in (-1.0, 1.0):
            for k in range(6):
                e = k % 2 == 0
                b((sx * 0.07, HY - 0.08 - k * 0.055, -0.165), (0.054 if e else 0.048, 0.057, 0.048 if e else 0.042), 0.78, weights=w)
            b((sx * 0.07, HY - 0.41, -0.165), (0.046, 0.04, 0.042), 0.6, weights=w)
            b((sx * 0.07, HY - 0.385, -0.165), (0.056, 0.02, 0.05), slot="cord", weights=w)
    elif style == "topknot" and not hatted:
        b((0, TOP + 0.055, -0.02), (0.085, 0.075, 0.085))
        b((0, TOP + 0.03, -0.02), (0.095, 0.022, 0.095), slot="cord")
    elif style == "shaggy":
        b((0, TOP + 0.012, 0.005), (x + 0.02, 0.05, z + 0.02))
        b((0, HY - 0.02, -z * 0.5 - 0.002), (x + 0.026, 0.3, 0.044))
        for i, (bx, h) in enumerate(zip((-0.1, -0.035, 0.03, 0.095), (0.07, 0.1, 0.06, 0.09))):
            b((bx, HY - 0.16 - h * 0.5, -0.137 - i * 0.003), (0.058, h, 0.04), 0.6)
        for sx in (-1.0, 1.0):
            b((sx * (x * 0.5 + 0.011), HY + 0.001, -0.035), (0.03, 0.272, 0.19))
            b((sx * (x * 0.5 + 0.01), HY + 0.02, 0.07), (0.024, 0.16, 0.05), 0.7)
            b((sx * (x * 0.5 + 0.012), HY - 0.165, -0.09), (0.026, 0.06, 0.05), 0.6)
            b((sx * (x * 0.5 + 0.0105), HY - 0.155, -0.02), (0.024, 0.04, 0.05))
        for i, (fx, l) in enumerate(zip((-0.105, -0.05, 0.005, 0.06, 0.112), (0.05, 0.075, 0.04, 0.07, 0.045))):
            b((fx, TOP - 0.008 - l * 0.5, HF - 0.006 - i * 0.0008), (0.052, l, 0.03), 0.6)
    elif style == "shaved":
        b((0, TOP + 0.003, 0.01), (x + 0.006, 0.008, z + 0.006), slot="stubble")
        b((0, HY + 0.06, -z * 0.5 + 0.007), (x + 0.006, 0.14, 0.006), slot="stubble")
        b((0, TOP - 0.017, z * 0.5 + 0.011), (x + 0.004, 0.03, 0.006), slot="stubble")
        for sx in (-1.0, 1.0):
            b((sx * (x * 0.5 + 0.004), HY + 0.08, -0.03), (0.006, 0.12, 0.16), slot="stubble")
    return p


def beard(rig, which, jaw):
    p = Piece(rig, "beard_" + which + ("" if jaw == "average" else "_" + jaw))
    out, down = JAWS[jaw]
    x = HEAD[0]
    b = lambda c, s, taper=1.0, **kw: p.box("hair", "neck", c, s, taper, **kw)
    if which != "shaggy":
        for sx in (-1.0, 1.0):   # two halves falling to the corners of the mouth
            b((sx * 0.024, HY - 0.0635, HF + 0.013 + sx * 0.0005), (0.052, 0.015, 0.018), 0.9, turn=rot("z", -sx * 0.13))
            b((sx * 0.055, HY - 0.074, HF + 0.0085 + sx * 0.0005), (0.02, 0.03 if which != "moustache" else 0.046, 0.016), 0.6, turn=rot("z", sx * 0.12))
    if which == "goatee":
        b((0, HY - 0.121, HF + 0.006), (0.07, 0.045, 0.026), 0.9)
        b((0.003, HY - 0.155, HF + 0.002), (0.048, 0.045, 0.028), 0.6)
    elif which in ("short", "full"):
        for i, (bx, l) in enumerate(((-0.078, 0.052), (-0.044, 0.058), (-0.008, 0.064), (0.03, 0.06), (0.068, 0.054))):
            b((bx, HY - 0.095 - i * 0.0007 - (l + down) * 0.5, HF + 0.002 + i * 0.0011), (0.042, l + down, 0.03), 0.8)
        for sx in (-1.0, 1.0):
            b((sx * (0.095 + out * 0.8), HY - 0.094 - down * 0.4, HF - 0.014), (0.048, 0.076 + down, 0.034), 0.8, turn=rot("z", -sx * 0.16))
            b((sx * (x * 0.5 - 0.016 + out), HY - 0.084 - down * 0.3, 0.069), (0.032, 0.09 + down, 0.128), 0.9, turn=rot("z", -sx * 0.16))
            b((sx * (x * 0.5 - 0.0047 + out * 0.4), HY - 0.022, 0.052), (0.018, 0.07, 0.044), 1.1)
        if which == "full":
            b((0, HY - 0.17, HF - 0.00525), (x * 0.76, 0.07, 0.05), 0.9)
            for i, (bx, l) in enumerate(((-0.062, 0.05), (-0.024, 0.075), (0.016, 0.085), (0.056, 0.06))):
                b((bx, HY - 0.195 - i * 0.0007 - l * 0.5, HF - 0.012 + i * 0.0012), (0.044, l, 0.05), 0.6)
    elif which == "shaggy":
        w = hang_w(HY - 0.2, HY - 0.5, 0.6)
        b((0, HY - 0.068, HF + 0.014), (0.15, 0.026, 0.022))
        for sx in (-1.0, 1.0):
            b((sx * 0.075, HY - 0.1, HF + 0.012), (0.03, 0.06, 0.02), 0.6)
            b((sx * (x * 0.5 - 0.0078 + out), HY - 0.08, 0.05), (0.044, 0.15, 0.13), 0.86)
            b((sx * 0.105, HY - 0.29, HF - 0.02), (0.04, 0.11, 0.05), 0.5, weights=w)
        b((0, HY - 0.12, HF + 0.008), (x * 0.86, 0.09, 0.03))
        b((0, HY - 0.2, HF - 0.01), (x * 0.8, 0.11, 0.08))
        b((0, HY - 0.305, HF), (x * 0.72, 0.15, 0.07), weights=w, rows=2)
        for i, l in enumerate((0.05, 0.09, 0.12, 0.15, 0.11, 0.08, 0.05)):
            b((-0.09 + i * 0.03, HY - 0.37 - l * 0.5, HF - 0.005 + i * 0.0015), (0.028, l, 0.05), 0.45, weights=w)
    return p


# --- the two files ------------------------------------------------------------------------

def trunk(rig):
    """What is cut for one body: anything that lies on the trunk."""
    out = [body(rig), loincloth(rig)]
    if rig.female:
        out += [bra(rig, True), bra(rig, False)]
    out += [tunic(rig, "tunic_fibre", "fibre", False), tunic(rig, "vest_leather", "leather", False),
            tunic(rig, "tunic_leather", "leather", True), tunic(rig, "tunic_cloth", "cloth", True),
            tie(rig, "tie_cord", "cord", 0.02, 0.02), tie(rig, "tie_thong", "lace", 0.024, 0.026), tie_cloth(rig)]
    out += [leggings(rig, k) for k in ("fibre", "leather", "cloth")]
    out += [trade(rig, k) for k in ("collar", "grass", "mantle", "fleece", "strap", "apron")]
    out += [fur_cloak(rig), rain_cape(rig, False), rain_cape(rig, True), cloth_cloak(rig)]
    out += [padded_tunic(rig), hide_armour(rig)]
    out += [head(rig, k) for k in JAWS] + [nose(rig, k) for k in NOSES]
    return out


def shared(rig):
    """What fits both bodies: it hangs on the head, forearms or shins alone."""
    out = [shoes(rig, k) for k in ("wraps_fibre", "wraps_fur", "moccasins")] + [mitts(rig), hat(rig)]
    out += [brow(rig, k) for k in BROWS]
    out += [hair(rig, k) for k in ("short", "long", "tied", "cropped", "shaggy", "braids", "topknot", "shaved")]
    out += [hair(rig, "tied", True), hair(rig, "topknot", True)]
    for k in ("moustache", "goatee"):
        out.append(beard(rig, k, "average"))
    for k in ("short", "full", "shaggy"):
        out += [beard(rig, k, j) for j in ("average", "square", "long")]
    return out


def main():
    out = {}
    for name, female in (("people_male", False), ("people_female", True)):
        rig = Rig(female)
        pieces = trunk(rig) + ([] if female else shared(rig))
        rows = []
        for p in pieces:
            verts, index, faces = [], {}, []
            for slot, corners in p.faces:
                ids, uvs = [], []
                for at, w, uv in corners:
                    key = (tuple(round(v, 5) for v in at), tuple(sorted(w.items())))
                    if key not in index:
                        index[key] = len(verts)
                        verts.append([list(key[0]), w])
                    ids.append(index[key])
                    uvs.append([round(uv[0] * SIZE, 3), round(uv[1] * SIZE, 3)])
                faces.append([slot, ids, uvs])
            rows.append({"name": p.name, "verts": verts, "faces": faces})
        out[name] = {"bones": [[n, b[0], list(b[1]), [math.degrees(b[2]), 0.0, math.degrees(b[3])]] for n, b in rig.bones.items()], "pieces": rows}
        print(name, len(rows), "pieces,", sum(len(r["faces"]) for r in rows), "faces; body", len(rows[0]["faces"]))
    (HERE / "people_shapes.json").write_text(json.dumps(out, separators=(",", ":")))


if __name__ == "__main__":
    main()
