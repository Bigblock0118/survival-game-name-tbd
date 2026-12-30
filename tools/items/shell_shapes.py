"""The shapes of the sea's shells, for shellfish_art.py and
shellfish_beds_art.py (made again rounder and without gaps when Kyle asked for
bigger shells, 2026-12-28).

Each function sets one shell into a plants_voxel Grid at c (metres, its
underside on c's height), turned by yaw about the upright. Every cell near the
shell is asked where it sits in it, so a turned shell has no holes.
"""
import math

MUSSEL = [(40, 44, 66), (34, 38, 58), (48, 52, 76)]
MUSSEL_RING = [(66, 70, 96), (60, 62, 88)]
MUSSEL_EDGE = [(92, 74, 52), (80, 64, 46)]
MUSSEL_WORN = [(132, 128, 146), (120, 116, 136)]
MUSSEL_IN = [(196, 204, 216), (184, 192, 208)]
MUSSEL_IN_EDGE = [(92, 96, 130), (82, 86, 118)]
OYSTER = [(132, 124, 108), (120, 112, 97), (144, 136, 118)]
OYSTER_FRILL = [(172, 162, 140), (162, 151, 130)]
OYSTER_IN = [(232, 230, 222), (222, 224, 218)]
OYSTER_SCAR = [(178, 168, 158)]
WINKLE = [(70, 62, 54), (62, 55, 48), (80, 71, 61)]
WINKLE_GROOVE = [(42, 37, 33)]
WINKLE_BAND = [(108, 98, 84), (100, 90, 76)]
WINKLE_LIP = [(206, 194, 172)]
WHELK = [(198, 180, 142), (186, 168, 131), (208, 192, 154)]
WHELK_RIB = [(168, 147, 111), (158, 138, 104)]
WHELK_GROOVE = [(130, 110, 82)]
WHELK_LIP = [(238, 226, 200)]
SCALLOP_RIB = [(224, 198, 172), (214, 186, 160)]
CLAM = [(222, 216, 198), (212, 206, 188)]
CLAM_RING = [(190, 180, 156), (182, 172, 148)]
CLAM_SIPHON = [(150, 120, 96), (138, 110, 88)]
COCKLE = [(224, 212, 182), (214, 201, 169)]
COCKLE_RIB = [(178, 152, 114), (168, 142, 106)]
COCKLE_RING = [(150, 122, 86)]
COCKLE_IN = [(240, 236, 226), (232, 228, 216)]
RAZOR = [(150, 122, 74), (138, 112, 68), (160, 132, 82)]
RAZOR_BAND = [(198, 182, 140), (188, 172, 130)]
RAZOR_IN = [(226, 220, 232), (216, 210, 226)]


def stamp(g, c, yaw, reach, high, at, pitch=0.0):
    """Ask at(t, s, u) for the colours of every cell near c: t metres along
    the shell, s across it, u up (None: no cell there). Pitch lifts its far
    end. Cells under the ground (below 0) are left out."""
    v = g.v
    fx, fz, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    n = int(math.ceil((reach + high * abs(sp)) / v)) + 1
    top = int(math.ceil((reach * abs(sp) + high) / v)) + 1
    i, j, k = g.i(c[0]), g.i(c[1]), g.i(c[2])
    for a in range(i - n, i + n + 1):
        for b in range(k - n, k + n + 1):
            dx, dz = a * v - c[0], b * v - c[2]
            along, s = dx * fx + dz * fz, dz * fx - dx * fz
            for y in range(max(0, j - top), j + top + 1):
                h = y * v - c[1]
                col = at(along * cp + h * sp, s, h * cp - along * sp)
                if col:
                    g.put(a * v, y * v, b * v, g.pick(col))


def mussel(g, c, yaw, r, pitch=0.0):
    """A blue mussel, r half its length: a point at the hinge, widening to a
    round end, its growth rings paler, worn white at the point."""
    def at(t, s, u):
        f = (t / r + 1) / 2
        if not 0 <= f <= 1:
            return None
        w = r * 0.46 * math.sin(math.pi * f ** 0.72) ** 0.7
        h = r * 0.3 * math.sin(math.pi * f ** 0.62) ** 0.8
        if u < -g.v * 0.5 or abs(s) > max(w, g.v * 0.6) or (s / max(w, g.v)) ** 2 + (u / max(h * 1.6, g.v)) ** 2 > 1:
            return None
        ring = f + 0.16 * (1 - (s / max(w, g.v)) ** 2)
        if ring < 0.2:
            return MUSSEL_WORN
        return MUSSEL_EDGE if ring > 1.05 else MUSSEL_RING if int(ring * 14) % 4 == 0 else MUSSEL
    stamp(g, c, yaw, r, r * 0.55, at, pitch)


def mussel_valve(g, c, yaw, r):
    """One empty valve lying cupped up, pearl blue within."""
    def at(t, s, u):
        f = (t / r + 1) / 2
        if not 0 <= f <= 1:
            return None
        w = max(r * 0.46 * math.sin(math.pi * f ** 0.72) ** 0.7, g.v * 0.6)
        q = abs(s) / w
        if q > 1:
            return None
        rim = min(1 - q, f * 2, (1 - f) * 3.5)
        floor = r * 0.26 * max(0.0, 1 - rim * 2.2)
        if not floor - g.v * 0.5 <= u < floor + g.v * 1.5:
            return None
        if u < floor + g.v * 0.5 or rim < 0.14:
            return MUSSEL
        return MUSSEL_IN_EDGE if rim < 0.32 else MUSSEL_IN
    stamp(g, c, yaw, r, r * 0.4, at)


def oyster(g, c, yaw, r, tilt=0.0, open_up=False, meat=None, old=False):
    """A flat oyster, r its radius: rough plates one on another, their edges
    frilled. Open, it is a shallow pearly dish."""
    p = g.r.uniform(0, math.tau)

    def at(t, s, u):
        a = math.atan2(s, t)
        rr = r * (1 + 0.09 * math.sin(2 * a + p) + 0.05 * math.sin(5 * a + p * 2) + 0.035 * math.sin(11 * a))
        d = math.hypot(t, s) / rr
        if d > 1:
            return None
        if open_up:
            floor = r * 0.16 * d ** 2
            if not -g.v * 0.5 <= u < floor + g.v * 1.5:
                return None
            if meat and d < 0.62:
                return meat if u < floor + g.v * 2.5 else None
            if u < floor + g.v * 0.5 or d > 0.86:
                return OYSTER_FRILL if d > 0.86 and int(a * 5) % 2 else OYSTER
            if old:
                return OYSTER_FRILL
            return OYSTER_SCAR if math.hypot(t - r * 0.2, s) < r * 0.17 else OYSTER_IN
        # Plates from the hinge outward, each step down a frilled edge.
        q = math.hypot(t + r * 0.25, s) / (rr * 1.12)
        step = int(q * 5) / 5.0
        if not -g.v * 0.5 <= u <= r * 0.34 * (1 - step ** 1.5) + g.v * 0.5:
            return None
        return OYSTER_FRILL if (q * 5) % 1 > 0.62 else OYSTER
    stamp(g, c, yaw, r * 1.15, r * 0.5, at, tilt)


def winkle(g, c, r):
    """A periwinkle, r its radius: a squat top-shaped spiral, a groove round
    each whorl, its opening a pale lip round a dark door."""
    yaw = g.r.uniform(0, math.tau)

    def at(t, s, u):
        h = u / (r * 1.75)
        if not -0.03 <= h <= 1:
            return None
        turn = (h * 3.1 - math.atan2(s, t) / math.tau) % 1.0
        prof = math.sqrt(max(0.0, 1 - ((h - 0.28) / 0.34) ** 2)) if h < 0.28 else 1 - ((h - 0.28) / 0.74) ** 1.15
        d = math.hypot(t, s)
        if d > r * max(prof, 0.0) * (0.93 + 0.1 * math.sin(math.pi * turn)) + g.v * 0.2:
            return None
        door = math.hypot(s, u - r * 0.5) / (r * 0.52)
        if t > r * 0.5 and door < 1:
            return WINKLE_LIP if door > 0.62 else WINKLE_GROOVE
        return WINKLE_GROOVE if turn < 0.15 and h > 0.3 else WINKLE_BAND if 0.42 < turn < 0.58 else WINKLE
    stamp(g, c, yaw, r * 1.1, r * 1.8, at)


def whelk(g, c, yaw, length, foot=False, meat=None):
    """A whelk lying on its side: a tall pointed spire of swelling whorls,
    ribbed, its pale opening at the wide end."""
    big = length * 0.27

    def at(t, s, u):
        f = t / length + 0.5      # 0 the open end, 1 the tip
        if not 0 <= f <= 1:
            return None
        rad = big * (0.5 + 0.5 * math.sin(math.pi / 2 * f / 0.27)) if f < 0.27 else big * (1 - (f - 0.27) / 0.75)
        whorl = 0.0 if f < 0.36 else ((f - 0.36) / 0.64) ** 0.8 * 4.5 % 1.0
        rad *= 1.0 if f < 0.36 else 0.88 + 0.16 * math.sin(math.pi * whorl)
        d = math.hypot(s, u - big * 0.86)
        if d > max(rad, g.v * 0.7) or u < -g.v * 0.5:
            return None
        if f < 0.4 and s > 0 and math.hypot((f - 0.17) / 0.2, (u - big * 0.8) / (big * 0.75)) < 1 and d > rad * 0.6:
            return WHELK_LIP if math.hypot((f - 0.17) / 0.2, (u - big * 0.8) / (big * 0.75)) > 0.6 else (meat or WHELK_GROOVE)
        if f > 0.36 and whorl < 0.17:
            return WHELK_GROOVE
        return WHELK_RIB if int((math.atan2(s, u - big * 0.86) + 4) * 3.2) % 2 == 0 and f > 0.12 else WHELK
    stamp(g, c, yaw, length * 0.55, big * 2.1, at)
    if foot or meat:      # its foot, out of the opening
        col = meat or [(226, 212, 176), (214, 198, 160)]
        stamp(g, (c[0] - math.cos(yaw) * length * 0.4 - math.sin(yaw) * big * 0.7, c[1], c[2] - math.sin(yaw) * length * 0.4 + math.cos(yaw) * big * 0.7),
              yaw, length * 0.2, big * 0.5, lambda t, s, u: col if (t / (length * 0.17)) ** 2 + (s / (big * 0.55)) ** 2 + (u / (big * 0.4)) ** 2 < 1 else None)


def scallop(g, c, yaw, r, cols, open_up=False, meat=None):
    """A scallop, r its radius: a round fan of raised ribs from the hinge,
    with an ear to either side of it."""
    def at(t, s, u):
        t += r                    # the hinge at 0, the fan's rim at 2r
        ear = 0 <= t < r * 0.42 and abs(s) < r * 0.66 - t * 0.25
        d = math.hypot(t - r, s) / r
        ang = math.atan2(s, t + r * 0.12)
        if (d > 1 or abs(ang) > 0.92) and not ear:
            return None
        rib = math.cos(ang * 15) > 0.0
        if open_up:
            floor = r * 0.16 * d ** 2
            if not -g.v * 0.5 <= u < floor + g.v * 1.5:
                return meat if meat and u > 0 and d < 0.5 and u < r * 0.22 else None
            return cols if d > 0.8 or u < floor + g.v * 0.5 else [(236, 226, 214), (226, 214, 204)]
        h = 0.0 if d > 1 else r * 0.36 * math.sqrt(max(0.0, 1 - d * d))
        if not -g.v * 0.5 <= u <= h + (g.v * 0.9 if rib and d <= 1 else g.v * 0.3):
            return None
        return SCALLOP_RIB if rib and 0.25 < d <= 1 and t > r * 0.4 else cols
    stamp(g, c, yaw, r * 1.1, r * 0.5, at)


def clam(g, c, yaw, r, meat=None):
    """A soft-shell clam, r half its length: a chalky oval with growth rings,
    gaping at one end for its siphon. Cooked, it lies open on its meat."""
    def at(t, s, u):
        if t > r * 0.8 and math.hypot(s, u - r * 0.2) < r * 0.17 and t < r * 1.3:
            return meat or CLAM_SIPHON
        d = math.hypot(t / r, s / (r * 0.64))
        if d > 1 or u < -g.v * 0.5 or u > r * 0.44 * math.sqrt(1 - d * d) + g.v * 0.4:
            return None
        if meat and d < 0.6:
            return meat
        q = math.hypot((t + r * 0.15) / r, s / (r * 0.64))
        return CLAM_RING if (q * 5.5) % 1 < 0.24 else CLAM
    stamp(g, c, yaw, r * 1.35, r * 0.5, at)


def cockle(g, c, yaw, r, closed=True, cupped_up=False, meat=None, buried=0):
    """A cockle, r its radius: a plump round shell, deep ribs fanning from the
    beak at its hinge. One valve lies cupped down, or up and white within."""
    sunk = buried * g.v

    def at(t, s, u):
        d = math.hypot(t, s * 1.06) / r
        if d > 1.02 or u < -g.v * 0.5:
            return None
        ang = math.atan2(s, t + r * 1.05)
        rib = math.cos(ang * 17) > -0.1
        ring = 0.62 < math.hypot(t + r * 0.7, s) / (r * 1.75) < 0.68
        if not closed and cupped_up:
            floor = r * 0.62 * d ** 2.4
            if not floor - g.v * 0.9 <= u < floor + g.v * 1.2:
                return None
            if meat and d < 0.6:
                return meat
            return COCKLE_IN if u > floor and d < 0.88 else COCKLE_RIB if rib else COCKLE
        h = r * (1.25 if closed else 0.72) * math.sqrt(max(0.0, 1 - d * d)) * (1 + 0.12 * max(0.0, -t / r))
        if u + sunk > h + (g.v * 0.7 if rib and d > 0.3 else 0.0):
            return None
        return COCKLE_RING if ring else COCKLE if rib else COCKLE_RIB
    stamp(g, c, yaw, r * 1.1, r * 1.6, at)


def razor(g, c, yaw, length, closed=True, meat=None, pitch=0.0, inside_up=False):
    """A razor clam from c on: long, square-ended and a little curved, like an
    old cut-throat razor. One valve alone is a long shallow trough."""
    w = length * 0.078

    def at(t, s, u):
        f = t / length
        if meat and -0.11 < f < 0 and abs(s) < w * 0.55 and -g.v * 0.5 <= u < w * 1.1:
            return meat
        if not 0 <= f <= 1:
            return None
        s -= (0.25 - (f - 0.5) ** 2) * length * 0.16
        if abs(s) > w or u < -g.v * 0.5:
            return None
        q = abs(s) / w
        band = (f * 7 + (0.5 if s > 0 else -0.5) * q) % 1 < 0.2
        if closed:
            return None if u > w * 1.15 * math.sqrt(1 - (q * 0.86) ** 2) else RAZOR_BAND if band else RAZOR
        if inside_up:
            floor = w * 0.55 * q ** 3
            return None if not floor - g.v * 0.9 <= u < floor + g.v else RAZOR_IN if q < 0.72 and u > floor - g.v * 0.3 else RAZOR
        h = w * 0.6 * math.sqrt(1 - q * q * 0.9)
        return None if not h - g.v * 1.2 <= u <= h + g.v * 0.2 else RAZOR_BAND if band else RAZOR
    stamp(g, c, yaw, length * 1.05, w * 1.4, at, pitch)
