#!/usr/bin/env python3
"""Cave camp paintings (asked for by Kyle, 2026-12-23; CaveCamps).

Draws, for each motif in data/discovery.json "cave_camps" "motifs":
  assets/textures/carvings/carving_<id>_cave.png   the decal on the rock (2 x 2 blocks)
  assets/guide/carving_<id>.png                    the journal sketch

Red ochre filled with charcoal outlines, worn by the rock, like the
painted caves of the Old Stone Age. Run from the repository root:
  python3 tools/caves/cave_paintings.py
"""
import math
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024          # drawn at this size, then scaled down
DECAL = 256
OCHRE = (158, 56, 31)
OCHRE_LIGHT = (184, 84, 46)
CHAR = (26, 22, 20)


class Pen:
    """Draws one motif in two inks (red fill, black line) on its own layers."""

    def __init__(self):
        self.red = Image.new("L", (S, S), 0)
        self.black = Image.new("L", (S, S), 0)
        self.spray = Image.new("L", (S, S), 0)
        self.r = ImageDraw.Draw(self.red)
        self.b = ImageDraw.Draw(self.black)
        self.sp = ImageDraw.Draw(self.spray)

    def fill(self, pts, ink="red"):
        (self.r if ink == "red" else self.b).polygon(pts, fill=255)

    def line(self, pts, w=14, ink="black", val=255):
        d = self.b if ink == "black" else self.r
        d.line(pts, fill=val, width=w, joint="curve")
        for p in (pts[0], pts[-1]):
            d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=val)

    def outline(self, pts, w=12):
        self.line(list(pts) + [pts[0]], w)

    def blob(self, c, rx, ry, ink="red", val=255):
        (self.r if ink == "red" else self.b).ellipse([c[0] - rx, c[1] - ry, c[0] + rx, c[1] + ry], fill=val)


def smooth(pts, n=6):
    """Chaikin rounding of a closed polygon."""
    for _ in range(n // 2):
        out = []
        for i in range(len(pts)):
            p, q = pts[i], pts[(i + 1) % len(pts)]
            out.append((0.75 * p[0] + 0.25 * q[0], 0.75 * p[1] + 0.25 * q[1]))
            out.append((0.25 * p[0] + 0.75 * q[0], 0.25 * p[1] + 0.75 * q[1]))
        pts = out
    return pts


def place(pts, ox, oy, k, flip=False):
    return [((-x if flip else x) * k + ox, y * k + oy) for x, y in pts]


# --- figures (unit coordinates, about 0..1 across) ----------------------------

DEER_BODY = [(0.0, 0.42), (0.1, 0.3), (0.35, 0.28), (0.62, 0.3), (0.74, 0.2), (0.8, 0.06), (0.9, 0.02), (0.98, 0.08),
             (0.9, 0.14), (0.84, 0.26), (0.78, 0.42), (0.7, 0.5), (0.62, 0.52), (0.3, 0.52), (0.12, 0.5)]
DEER_LEGS = [[(0.12, 0.48), (0.08, 0.68), (0.1, 0.86)], [(0.24, 0.5), (0.26, 0.7), (0.22, 0.86)],
             [(0.62, 0.5), (0.6, 0.7), (0.62, 0.86)], [(0.7, 0.48), (0.74, 0.68), (0.72, 0.86)]]


def deer(p, ox, oy, k, stag=False, flip=False):
    body = smooth(place(DEER_BODY, ox, oy, k, flip))
    p.fill(body)
    p.outline(body, max(6, int(k * 0.025)))
    for leg in DEER_LEGS:
        p.line(place(leg, ox, oy, k, flip), max(7, int(k * 0.035)))
    p.line(place([(0.0, 0.42), (-0.06, 0.36)], ox, oy, k, flip), max(5, int(k * 0.02)))
    if stag:
        for side in (0.0, 0.05):
            tine = [(0.84 + side, 0.06), (0.8 + side, -0.12), (0.74 + side, -0.26)]
            p.line(place(tine, ox, oy, k, flip), max(5, int(k * 0.022)))
            for t in ((0.81, -0.1, 0.9, -0.16), (0.77, -0.19, 0.86, -0.26), (0.79, -0.04, 0.72, -0.1)):
                p.line(place([(t[0] + side, t[1]), (t[2] + side, t[3])], ox, oy, k, flip), max(4, int(k * 0.018)))


BOAR_BODY = [(0.0, 0.5), (0.04, 0.34), (0.16, 0.2), (0.34, 0.12), (0.52, 0.14), (0.68, 0.22), (0.82, 0.34), (0.95, 0.44),
             (1.0, 0.52), (0.94, 0.58), (0.8, 0.6), (0.6, 0.66), (0.3, 0.66), (0.1, 0.62)]


def boar(p, ox, oy, k, flip=False):
    body = smooth(place(BOAR_BODY, ox, oy, k, flip))
    p.fill(body)
    p.outline(body, int(k * 0.022))
    # the bristles along the back
    for i in range(12):
        t = i / 11.0
        x = 0.12 + t * 0.6
        y = 0.2 - math.sin(t * math.pi) * 0.08 + 0.02
        p.line(place([(x, y + 0.02), (x - 0.02, y - 0.07)], ox, oy, k, flip), int(k * 0.014))
    for leg in [[(0.14, 0.6), (0.12, 0.84)], [(0.3, 0.64), (0.32, 0.86)], [(0.62, 0.64), (0.6, 0.86)], [(0.76, 0.6), (0.8, 0.84)]]:
        p.line(place(leg, ox, oy, k, flip), int(k * 0.04))
    p.line(place([(0.92, 0.5), (0.98, 0.42), (0.95, 0.38)], ox, oy, k, flip), int(k * 0.014))   # tusk
    p.blob(place([(0.84, 0.4)], ox, oy, k, flip)[0], k * 0.012, k * 0.012, "black")
    p.line(place([(0.0, 0.46), (-0.06, 0.4), (-0.04, 0.34)], ox, oy, k, flip), int(k * 0.012))   # tail


def person(p, ox, oy, k, arm=None, w=None, ink="black"):
    """A stick figure standing at (ox, oy) feet, k tall."""
    w = w or max(7, int(k * 0.06))
    head = (ox, oy - k * 0.9)
    p.blob(head, k * 0.07, k * 0.08, ink)
    hip = (ox, oy - k * 0.42)
    neck = (ox, oy - k * 0.8)
    p.line([neck, hip], w, ink)
    p.line([hip, (ox - k * 0.16, oy)], w, ink)
    p.line([hip, (ox + k * 0.14, oy)], w, ink)
    sh = (ox, oy - k * 0.72)
    if arm:
        p.line([sh, arm], w, ink)
    p.line([sh, (ox - k * 0.18, oy - k * 0.5)], w, ink)
    return sh


def spear(p, a, b, k):
    p.line([a, b], max(6, int(k * 0.012)))
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    ux, uy = dx / n, dy / n
    tip = (b[0] + ux * k * 0.05, b[1] + uy * k * 0.05)
    p.fill([tip, (b[0] - uy * k * 0.015, b[1] + ux * k * 0.015), (b[0] + uy * k * 0.015, b[1] - ux * k * 0.015)], "black")


def hand_shape(cx, cy, k, ang):
    """A hand's outline (palm and five fingers), as polygons."""
    polys = []
    ca, sa = math.cos(ang), math.sin(ang)

    def rot(x, y):
        return (cx + (x * ca - y * sa) * k, cy + (x * sa + y * ca) * k)

    palm = [(-0.22, 0.05), (0.22, 0.05), (0.24, 0.4), (0.12, 0.55), (-0.14, 0.55), (-0.24, 0.38)]
    polys.append([rot(*q) for q in smooth(palm, 4)])
    fingers = [(-0.34, 0.25, -0.62, -0.02, 0.07), (-0.16, 0.04, -0.26, -0.5, 0.065), (0.0, 0.02, -0.02, -0.6, 0.065),
               (0.15, 0.04, 0.2, -0.54, 0.062), (0.24, 0.1, 0.36, -0.32, 0.055)]
    for (x0, y0, x1, y1, r) in fingers:
        dx, dy = x1 - x0, y1 - y0
        n = math.hypot(dx, dy)
        px, py = -dy / n * r, dx / n * r
        f = [(x0 + px, y0 + py), (x1 + px, y1 + py)]
        for i in range(7):
            a2 = math.atan2(py, px) - math.pi * i / 6.0
            f.append((x1 + math.cos(a2) * r, y1 + math.sin(a2) * r))
        f += [(x1 - px, y1 - py), (x0 - px, y0 - py)]
        polys.append([rot(*q) for q in f])
    return polys


# --- motifs -------------------------------------------------------------------

def m_hands(p, rnd):
    spots = [(300, 350, -0.25), (530, 290, 0.05), (750, 370, 0.3), (380, 640, -0.1), (640, 650, 0.18)]
    stencil = Image.new("L", (S, S), 0)
    sd = ImageDraw.Draw(stencil)
    for i, (x, y, a) in enumerate(spots):
        k = 200 + rnd.uniform(-20, 20)
        if i in (3,):
            for poly in hand_shape(x, y, k, a):
                p.b.polygon(poly, fill=255)   # a hand pressed on in black
            continue
        # spray: a soft red halo with the hand left bare inside it
        p.sp.ellipse([x - k * 0.75, y - k * 0.85, x + k * 0.75, y + k * 0.7], fill=255)
        for poly in hand_shape(x, y, k, a):
            sd.polygon(poly, fill=255)
    for poly in hand_shape(840, 640, 180, 0.4):
        p.b.polygon(poly, fill=255)
    spray = p.spray.filter(ImageFilter.GaussianBlur(40))
    spray = Image.eval(spray, lambda v: min(255, int(v * 1.5)))
    p.red.paste(Image.composite(Image.new("L", (S, S), 0), spray, stencil.filter(ImageFilter.GaussianBlur(3))), (0, 0))
    # a few dots in a row, as in the old caves
    for i in range(6):
        p.blob((180 + i * 60, 860 + (i % 2) * 10), 16, 16)


def m_deer(p, rnd):
    deer(p, 90, 380, 300, stag=False)
    deer(p, 400, 330, 330, stag=True)
    deer(p, 640, 460, 270, stag=False)
    deer(p, 300, 660, 220, stag=False)


def m_boar(p, rnd):
    boar(p, 250, 300, 520, flip=False)
    spear(p, (420, 200), (520, 430), 900)
    spear(p, (560, 180), (600, 420), 900)
    person(p, 170, 860, 280, arm=(100, 520))
    spear(p, (60, 640), (150, 520), 700)
    person(p, 880, 860, 260, arm=(950, 560))


def m_bear(p, rnd):
    bear = [(0.3, 1.0), (0.32, 0.7), (0.26, 0.5), (0.3, 0.3), (0.36, 0.18), (0.4, 0.08), (0.46, 0.02), (0.54, 0.04),
            (0.58, 0.1), (0.54, 0.16), (0.5, 0.18), (0.56, 0.3), (0.72, 0.26), (0.76, 0.3), (0.62, 0.38), (0.6, 0.5),
            (0.66, 0.72), (0.62, 1.0), (0.5, 1.0), (0.48, 0.8), (0.42, 0.8), (0.42, 1.0)]
    pts = smooth(place(bear, -40, 60, 860))
    p.fill(pts)
    p.outline(pts, 16)
    p.blob(place([(0.5, 0.1)], -40, 60, 860)[0], 9, 9, "black")
    p.blob(place([(0.47, 0.02)], -40, 60, 860)[0], 18, 18)
    person(p, 780, 900, 230, arm=(860, 700))
    spear(p, (900, 760), (800, 560), 700)
    person(p, 900, 900, 200, arm=(960, 780))


def m_torch(p, rnd):
    person(p, 470, 900, 480, arm=(630, 450))
    p.line([(630, 450), (668, 350)], 20)
    flame = [(668, 350), (640, 300), (650, 240), (680, 170), (690, 250), (720, 215), (724, 290), (700, 350)]
    p.fill(smooth(flame, 4))
    for i in range(5):
        a = -1.9 + i * 0.5
        p.line([(684 + math.cos(a) * 120, 265 + math.sin(a) * 120), (684 + math.cos(a) * 175, 265 + math.sin(a) * 175)], 14, "red")
    # the dark ahead: the walls of the passage drawn in black
    p.line([(110, 160), (220, 330), (240, 620), (150, 900)], 18)
    p.line([(930, 160), (850, 440), (890, 700), (960, 900)], 18)


def heron(p, ox, oy, k, dip=False, flip=False):
    body = smooth(place([
        (0.02, 0.42), (0.14, 0.28), (0.34, 0.25), (0.48, 0.30),
        (0.50, 0.41), (0.36, 0.49), (0.16, 0.50), (0.04, 0.46)
    ], ox, oy, k, flip))
    p.fill(body)
    p.outline(body, max(6, int(k * 0.024)))
    # tail plume
    p.line(place([(0.04, 0.44), (-0.06, 0.47)], ox, oy, k, flip), max(5, int(k * 0.018)))
    p.line(place([(0.05, 0.40), (-0.05, 0.39)], ox, oy, k, flip), max(5, int(k * 0.016)))
    if dip:
        neck_pts = [(0.44, 0.32), (0.50, 0.16), (0.60, 0.10), (0.69, 0.17), (0.72, 0.31)]
        head_c = (0.72, 0.31)
        beak = [(0.75, 0.34), (0.88, 0.55)]
        crest = [(0.68, 0.26), (0.60, 0.18)]
        eye = (0.74, 0.30)
    else:
        neck_pts = [(0.44, 0.31), (0.49, 0.18), (0.46, 0.06), (0.53, -0.02)]
        head_c = (0.53, -0.02)
        beak = [(0.59, -0.02), (0.82, 0.03)]
        crest = [(0.48, -0.05), (0.37, -0.09)]
        eye = (0.55, -0.03)
    # bold continuous neck (charcoal casing punched out over red ochre fill)
    npts = place(neck_pts, ox, oy, k, flip)
    nw_out = max(12, int(k * 0.072))
    nw_in = max(8, int(k * 0.038))
    p.line(npts, nw_out, "black")
    p.line(npts, nw_in, "black", val=0)
    p.line(npts, nw_in, "red")
    # head drawn directly on the neck tip
    hc = place([head_c], ox, oy, k, flip)[0]
    rx, ry = k * 0.062, k * 0.048
    p.blob(hc, rx + k * 0.014, ry + k * 0.014, "black")
    p.blob(hc, rx, ry, "black", val=0)
    p.blob(hc, rx, ry, "red")
    p.line(place(beak, ox, oy, k, flip), max(5, int(k * 0.019)))
    p.line(place(crest, ox, oy, k, flip), max(4, int(k * 0.014)))
    p.blob(place([eye], ox, oy, k, flip)[0], k * 0.012, k * 0.012, "black")
    # long wading legs
    for leg in [[(0.24, 0.48), (0.20, 0.72), (0.22, 1.00)], [(0.34, 0.48), (0.41, 0.70), (0.34, 1.00)]]:
        p.line(place(leg, ox, oy, k, flip), max(6, int(k * 0.022)))


def duck(p, ox, oy, k, flip=False):
    body = smooth(place([
        (0.0, 0.46), (0.08, 0.56), (0.22, 0.42), (0.50, 0.40),
        (0.66, 0.34), (0.76, 0.44), (0.74, 0.60), (0.58, 0.68),
        (0.22, 0.68), (0.05, 0.58)
    ], ox, oy, k, flip))
    p.fill(body)
    p.outline(body, max(5, int(k * 0.040)))
    # continuous neck stroke directly joining body and head
    npts = place([(0.61, 0.42), (0.64, 0.24)], ox, oy, k, flip)
    p.line(npts, max(12, int(k * 0.14)), "black")
    p.line(npts, max(8, int(k * 0.08)), "black", val=0)
    p.line(npts, max(8, int(k * 0.08)), "red")
    hc = place([(0.65, 0.22)], ox, oy, k, flip)[0]
    p.blob(hc, k * 0.125, k * 0.11, "black")
    p.blob(hc, k * 0.095, k * 0.082, "black", val=0)
    p.blob(hc, k * 0.095, k * 0.082, "red")
    p.line(place([(0.74, 0.22), (0.91, 0.25)], ox, oy, k, flip), max(5, int(k * 0.042)))
    p.blob(place([(0.69, 0.20)], ox, oy, k, flip)[0], k * 0.022, k * 0.022, "black")
    p.line(place([(0.24, 0.52), (0.44, 0.54)], ox, oy, k, flip), max(4, int(k * 0.026)))


def fish(p, ox, oy, k, flip=False):
    body = smooth(place([
        (0.18, 0.50), (0.34, 0.32), (0.62, 0.28), (0.86, 0.42),
        (0.96, 0.50), (0.86, 0.58), (0.62, 0.72), (0.34, 0.68)
    ], ox, oy, k, flip))
    tail = place([(0.22, 0.50), (0.02, 0.30), (0.09, 0.50), (0.02, 0.70)], ox, oy, k, flip)
    p.fill(tail)
    p.outline(tail, max(5, int(k * 0.038)))
    p.fill(body)
    p.outline(body, max(5, int(k * 0.042)))
    p.line(place([(0.44, 0.30), (0.38, 0.18), (0.56, 0.28)], ox, oy, k, flip), max(4, int(k * 0.028)))
    p.line(place([(0.68, 0.36), (0.64, 0.50), (0.68, 0.64)], ox, oy, k, flip), max(4, int(k * 0.026)))
    p.blob(place([(0.81, 0.46)], ox, oy, k, flip)[0], k * 0.028, k * 0.028, "black")


def wolf(p, ox, oy, k, flip=False):
    body = smooth(place([
        (0.10, 0.44), (0.24, 0.36), (0.48, 0.36), (0.66, 0.30),
        (0.76, 0.25), (0.84, 0.28), (0.98, 0.35), (0.96, 0.42),
        (0.82, 0.44), (0.70, 0.50), (0.48, 0.52), (0.26, 0.52),
        (0.12, 0.50)
    ], ox, oy, k, flip))
    p.fill(body, "black")
    # bushy drooping tail
    tail = smooth(place([
        (0.13, 0.42), (0.01, 0.46), (-0.12, 0.59), (-0.06, 0.64),
        (0.06, 0.55), (0.15, 0.50)
    ], ox, oy, k, flip), 4)
    p.fill(tail, "black")
    # pointed ears
    p.fill(place([(0.70, 0.28), (0.66, 0.12), (0.77, 0.24)], ox, oy, k, flip), "black")
    p.fill(place([(0.76, 0.27), (0.79, 0.14), (0.84, 0.28)], ox, oy, k, flip), "black")
    # crouching legs
    for leg in [
        [(0.18, 0.48), (0.11, 0.66), (0.16, 0.80)],
        [(0.28, 0.49), (0.24, 0.67), (0.29, 0.80)],
        [(0.58, 0.48), (0.63, 0.67), (0.71, 0.80)],
        [(0.66, 0.46), (0.74, 0.64), (0.82, 0.78)],
    ]:
        p.line(place(leg, ox, oy, k, flip), max(7, int(k * 0.048)), "black")


def seated_person(p, ox, oy, k, facing=1, reach=True, ink="black"):
    """A stick figure seated on the ground at (ox, oy) facing +1 (right) or -1 (left)."""
    w = max(8, int(k * 0.072))
    hip = (ox, oy - k * 0.18)
    neck = (ox + facing * k * 0.07, oy - k * 0.66)
    head = (ox + facing * k * 0.09, oy - k * 0.81)
    p.blob(head, k * 0.10, k * 0.11, ink)
    p.line([neck, hip], w, ink)
    # bent knees reaching toward the fire
    knee = (ox + facing * k * 0.26, oy - k * 0.27)
    foot = (ox + facing * k * 0.31, oy)
    p.line([hip, knee, foot], w, ink)
    # back leg tucked slightly
    knee2 = (ox + facing * k * 0.18, oy - k * 0.20)
    foot2 = (ox + facing * k * 0.22, oy)
    p.line([hip, knee2, foot2], max(6, int(w * 0.82)), ink)
    sh = (ox + facing * k * 0.06, oy - k * 0.56)
    if reach:
        p.line([sh, (ox + facing * k * 0.30, oy - k * 0.47), (ox + facing * k * 0.40, oy - k * 0.51)], w, ink)
    p.line([sh, (ox - facing * k * 0.10, oy - k * 0.34)], max(6, int(w * 0.85)), ink)


def m_waterbirds(p, rnd):
    # Wavy waterlines separating wading birds from the fish below
    top_wave = [(70 + i * 24, 585 + math.sin(i * 0.36) * 11) for i in range(38)]
    bot_wave = [(130 + i * 26, 622 + math.sin(i * 0.42 + 1.4) * 8) for i in range(30)]
    p.line(top_wave, 11, "black")
    p.line(bot_wave, 7, "black")
    # Reeds on the banks
    for base, tip, r in [((105, 585), (85, 290), 12), ((128, 585), (145, 340), 10), ((900, 585), (925, 305), 12)]:
        p.line([base, ((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2), tip], 8, "black")
        p.blob(tip, r, r * 2.1, "black")
    # Two tall wading herons facing across the water
    heron(p, 130, 175, 420, dip=False, flip=False)
    heron(p, 895, 205, 390, dip=True, flip=True)
    # Two plump ducks swimming on the waterline
    duck(p, 355, 435, 195, flip=False)
    duck(p, 675, 455, 170, flip=True)
    # A shoal of five fish swimming below
    fish(p, 120, 650, 210, flip=False)
    fish(p, 415, 635, 195, flip=False)
    fish(p, 690, 660, 200, flip=False)
    fish(p, 265, 765, 205, flip=False)
    fish(p, 555, 770, 190, flip=False)


def m_wolves_deer(p, rnd):
    # Central proud stag in red ochre
    deer(p, 305, 330, 395, stag=True, flip=False)
    # Four crouching wolves drawn in charcoal ringing the stag closely
    wolf(p, 95, 165, 270, flip=False)
    wolf(p, 925, 175, 260, flip=True)
    wolf(p, 110, 645, 280, flip=False)
    wolf(p, 915, 640, 275, flip=True)


def m_family_fire(p, rnd):
    # Rough rock overhang framing the family ("under the rock")
    arch = [
        (82, 815), (96, 560), (132, 345), (255, 190), (420, 128),
        (540, 116), (725, 165), (868, 305), (922, 535), (942, 815)
    ]
    p.line(arch, 20, "black")
    p.line([(125, 808), (350, 802), (512, 808), (690, 802), (900, 808)], 11, "black")
    # Hearth sticks and stones
    p.line([(445, 782), (580, 758)], 16, "black")
    p.line([(450, 758), (575, 782)], 16, "black")
    for sx, sy, rx, ry in [(438, 790, 20, 13), (475, 794, 18, 12), (512, 796, 22, 13), (549, 794, 18, 12), (586, 790, 20, 13)]:
        p.blob((sx, sy), rx, ry, "black")
    # Bright red flame with radiating heat lines
    flame = [
        (512, 768), (458, 725), (446, 645), (468, 568), (492, 618),
        (512, 430), (540, 582), (566, 525), (582, 638), (566, 728)
    ]
    p.fill(smooth(flame, 4), "red")
    for i in range(7):
        a = -2.45 + i * 0.41
        p.line([
            (512 + math.cos(a) * 145, 585 + math.sin(a) * 145),
            (512 + math.cos(a) * 200, 585 + math.sin(a) * 200)
        ], 12, "red")
    # Seated family: tall adults on the flanks, small children closer to the flame
    seated_person(p, 215, 795, 345, facing=1, reach=True)
    seated_person(p, 355, 795, 220, facing=1, reach=True)
    seated_person(p, 670, 795, 210, facing=-1, reach=True)
    seated_person(p, 805, 795, 335, facing=-1, reach=True)


MOTIFS = {
    "cave_hands": m_hands,
    "cave_deer": m_deer,
    "cave_boar": m_boar,
    "cave_bear": m_bear,
    "cave_torch": m_torch,
    "cave_waterbirds": m_waterbirds,
    "cave_wolves_deer": m_wolves_deer,
    "cave_family_fire": m_family_fire,
}


def wear(size, seed, base=0.75):
    """A worn-paint mask: patchy, with flecks where the rock shows through."""
    rnd = random.Random(seed)
    small = Image.new("L", (32, 32))
    small.putdata([int(255 * (base + (1 - base) * rnd.random())) for _ in range(32 * 32)])
    m = small.resize((size, size), Image.BICUBIC)
    fleck = Image.new("L", (size, size), 255)
    fd = ImageDraw.Draw(fleck)
    for _ in range(size * 2):
        x, y = rnd.randrange(size), rnd.randrange(size)
        r = rnd.uniform(0.5, 2.0) * size / 256
        fd.ellipse([x - r, y - r, x + r, y + r], fill=rnd.randrange(0, 140))
    return Image.blend(m, fleck, 0.35)


def decal(pen, seed):
    red = pen.red.resize((DECAL, DECAL), Image.LANCZOS)
    black = pen.black.resize((DECAL, DECAL), Image.LANCZOS)
    w = wear(DECAL, seed)
    out = Image.new("RGBA", (DECAL, DECAL), (0, 0, 0, 0))
    redc = Image.new("RGBA", (DECAL, DECAL), OCHRE + (255,))
    redc.putalpha(_mul(Image.eval(red, lambda v: int(v * 0.85)), w))
    out.alpha_composite(redc)
    bc = Image.new("RGBA", (DECAL, DECAL), CHAR + (255,))
    bc.putalpha(_mul(Image.eval(black, lambda v: int(v * 0.9)), w))
    out.alpha_composite(bc)
    return out


def _mul(a, b):
    return Image.frombytes("L", a.size, bytes(x * y // 255 for x, y in zip(a.tobytes(), b.tobytes())))


def _font(names, size):
    for n in names:
        try:
            return ImageFont.truetype(n, size)
        except OSError:
            pass
    return ImageFont.load_default()


def sketch(pen, title):
    W, H = 600, 520
    im = Image.new("RGB", (W, H), (220, 208, 178))
    rnd = random.Random(title)
    px = im.load()
    for y in range(H):
        for x in range(W):
            v = rnd.randint(-6, 6)
            c = px[x, y]
            px[x, y] = (c[0] + v, c[1] + v, c[2] + v)
    d = ImageDraw.Draw(im)
    d.rectangle([6, 6, W - 7, H - 7], outline=(120, 104, 84), width=3)
    fnt = _font(["/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", "georgiab.ttf", "timesbd.ttf"], 26)
    small = _font(["/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf", "georgia.ttf", "times.ttf"], 16)
    tw = d.textlength(title, font=fnt)
    d.text(((W - tw) / 2, 20), title, fill=(58, 44, 32), font=fnt)
    cap = "copied from a painting in a cave"
    cw = d.textlength(cap, font=small)
    d.text(((W - cw) / 2, H - 34), cap, fill=(110, 94, 74), font=small)
    box = 400
    red = pen.red.resize((box, box), Image.LANCZOS)
    black = pen.black.resize((box, box), Image.LANCZOS)
    ox, oy = (W - box) // 2, 66
    im.paste(Image.new("RGB", (box, box), (150, 62, 38)), (ox, oy), Image.eval(red, lambda v: int(v * 0.8)))
    im.paste(Image.new("RGB", (box, box), (52, 40, 30)), (ox, oy), black)
    return im


def main():
    import argparse
    import json
    ap = argparse.ArgumentParser(description="Draw cave camp paintings (decal and guide sketch).")
    ap.add_argument("--only", default="", help="Comma-separated motif ids to draw (default: all).")
    args = ap.parse_args()
    only = {s.strip() for s in args.only.split(",") if s.strip()}
    motifs = json.load(open("data/discovery.json"))["cave_camps"]["motifs"]
    for i, m in enumerate(motifs):
        mid = m["id"]
        if only and mid not in only:
            continue
        pen = Pen()
        MOTIFS[mid](pen, random.Random(mid))
        decal(pen, 100 + i).save("assets/textures/carvings/carving_%s_cave.png" % mid)
        sketch(pen, m["title"]).save("assets/guide/carving_%s.png" % mid)
        print("drew", mid)


if __name__ == "__main__":
    main()
