#!/usr/bin/env python3
"""The small "at a glance" pictures for the HUD and inventory: time of day,
season, weather, wind, air temperature and load. Flat shapes like the pack's icons in
assets/ui/icons, drawn at four times the size and brought down to 32 px.
Original art, made for this game. Run from anywhere:
    python3 tools/ui/glance_icons.py
"""
import math
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "glance")
S = 4                      # drawn at S times the size
SIZE = 32

GOLD = (232, 190, 98, 255)
ORANGE = (221, 140, 84, 255)
MOON = (206, 212, 236, 255)
SPRING = (150, 196, 112, 255)
PINK = (222, 150, 160, 255)
AUTUMN = (212, 126, 66, 255)
ICE = (158, 202, 232, 255)
AIR = (176, 210, 214, 255)
SACK = (190, 164, 122, 255)
CLOUD = (196, 200, 204, 255)
DULL = (150, 154, 164, 255)
RAIN = (122, 178, 206, 255)
DARK = (45, 41, 34, 255)


def new():
    im = Image.new("RGBA", (SIZE * S, SIZE * S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def p(*xy):
    return [v * S for v in xy]


def line(d, pts, col, w):
    pts = [(x * S, y * S) for x, y in pts]
    d.line(pts, fill=col, width=int(w * S), joint="curve")
    r = w * S / 2
    for x, y in (pts[0], pts[-1]):
        d.ellipse([x - r, y - r, x + r, y + r], fill=col)


def rays(d, cx, cy, r0, r1, col, angles, w=2.6):
    for a in angles:
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        line(d, [(cx + c * r0, cy - s * r0), (cx + c * r1, cy - s * r1)], col, w)


def day():
    im, d = new()
    d.ellipse(p(9, 9, 23, 23), fill=GOLD)
    rays(d, 16, 16, 10.5, 14, GOLD, range(0, 360, 45))
    return im


def horizon(up):
    im, d = new()
    col = GOLD if up else ORANGE
    d.pieslice(p(8, 14, 24, 30), 180, 360, fill=col)
    rays(d, 16, 22, 11, 13.5, col, (20, 55, 125, 160))
    line(d, [(3, 25), (29, 25)], col, 2.6)
    # An arrow above the sun: up for dawn, down for dusk.
    tip, base = (3, 8) if up else (9, 4)
    line(d, [(16, base), (16, tip)], col, 2.4)
    line(d, [(12.5, tip + (3.5 if up else -3.5)), (16, tip), (19.5, tip + (3.5 if up else -3.5))], col, 2.4)
    return im


def night():
    im, d = new()
    d.ellipse(p(4, 6, 24, 26), fill=MOON)
    cut = Image.new("L", im.size, 0)
    ImageDraw.Draw(cut).ellipse(p(11, 2, 29, 20), fill=255)
    im.paste((0, 0, 0, 0), (0, 0), cut)
    d = ImageDraw.Draw(im)
    for x, y, r in ((24, 9, 3.2), (26.5, 21, 2.2)):
        d.polygon([(a * S, b * S) for a, b in ((x, y - r), (x + r * 0.3, y - r * 0.3), (x + r, y),
                  (x + r * 0.3, y + r * 0.3), (x, y + r), (x - r * 0.3, y + r * 0.3), (x - r, y),
                  (x - r * 0.3, y - r * 0.3))], fill=MOON)
    return im


def leaf(d, x0, y0, x1, y1, width, col):
    """A pointed leaf from (x0, y0) to (x1, y1)."""
    dx, dy = x1 - x0, y1 - y0
    ln = math.hypot(dx, dy)
    nx, ny = -dy / ln, dx / ln
    left, right = [], []
    for i in range(21):
        t = i / 20
        h = math.sin(math.pi * t) * width
        left.append(((x0 + dx * t + nx * h) * S, (y0 + dy * t + ny * h) * S))
        right.append(((x0 + dx * t - nx * h) * S, (y0 + dy * t - ny * h) * S))
    d.polygon(left + right[::-1], fill=col)


def spring():
    im, d = new()
    line(d, [(16, 28), (16, 15)], SPRING, 3)
    leaf(d, 16, 18, 3, 9, 5, SPRING)
    leaf(d, 16, 15, 29, 4, 5.5, SPRING)
    line(d, [(8, 29), (24, 29)], SPRING, 2.4)
    return im


def summer():
    im, d = new()
    for k in range(5):
        a = math.radians(90 + 72 * k)
        cx, cy = 16 + math.cos(a) * 8, 16.5 - math.sin(a) * 8
        d.ellipse(p(cx - 6, cy - 6, cx + 6, cy + 6), fill=PINK)
    d.ellipse(p(11, 11.5, 21, 21.5), fill=GOLD)
    return im


def autumn():
    im, d = new()
    leaf(d, 7, 25, 28, 4, 9, AUTUMN)
    line(d, [(3, 29), (20, 12)], AUTUMN, 2.4)
    line(d, [(8, 24), (22, 10)], DARK, 1.4)
    for a, b in (((13, 19), (13, 13)), ((17, 15), (23, 15))):
        line(d, [a, b], DARK, 1.2)
    return im


def winter():
    im, d = new()
    for k in range(6):
        a = math.radians(90 + 60 * k)
        c, s = math.cos(a), -math.sin(a)
        line(d, [(16, 16), (16 + c * 13, 16 + s * 13)], ICE, 2.4)
        bx, by = 16 + c * 8, 16 + s * 8
        for side in (-1, 1):
            b = a + side * math.radians(48)
            line(d, [(bx, by), (bx + math.cos(b) * 4.5, by - math.sin(b) * 4.5)], ICE, 2)
    return im


def air():
    """A thermometer with wind beside it: the air, not your body."""
    im, d = new()
    d.rounded_rectangle(p(6, 3, 14, 24), radius=4 * S, fill=AIR)
    d.ellipse(p(4, 18, 16, 30), fill=AIR)
    d.rounded_rectangle(p(8.6, 6, 11.4, 22), radius=1.4 * S, fill=DARK)
    d.rounded_rectangle(p(8.6, 14, 11.4, 22), radius=1.4 * S, fill=AIR)
    d.ellipse(p(7, 21, 13, 27), fill=DARK)
    d.ellipse(p(8.2, 22.2, 11.8, 25.8), fill=AIR)
    for y, x1 in ((8, 28), (14, 30), (20, 26)):
        line(d, [(19, y), (x1, y)], AIR, 2.4)
    return im


def load():
    """A tied sack: what you carry."""
    im, d = new()
    d.ellipse(p(4, 11, 28, 30), fill=SACK)
    d.polygon([(a * S, b * S) for a, b in ((11, 3), (16, 6), (21, 3), (19, 12), (13, 12))], fill=SACK)
    line(d, [(11.5, 12), (20.5, 12)], DARK, 2)
    return im


def cloud_shape(d, dy, col):
    d.ellipse(p(3, 11 + dy, 15, 23 + dy), fill=col)
    d.ellipse(p(9, 4 + dy, 23, 19 + dy), fill=col)
    d.ellipse(p(18, 10 + dy, 30, 22 + dy), fill=col)
    d.rounded_rectangle(p(5, 15 + dy, 28, 23 + dy), radius=4 * S, fill=col)


def cloud():
    im, d = new()
    cloud_shape(d, 2, CLOUD)
    return im


def rain():
    im, d = new()
    cloud_shape(d, -3, CLOUD)
    for x in (10, 17, 24):
        line(d, [(x, 23), (x - 3, 29)], RAIN, 2.8)
    return im


def snow():
    im, d = new()
    cloud_shape(d, -3, CLOUD)
    for x, y in ((8, 25), (16, 28), (24, 25)):
        for a in (0, 60, 120):
            c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
            line(d, [(x - c * 3, y - s * 3), (x + c * 3, y + s * 3)], ICE, 1.4)
    return im


def storm():
    im, d = new()
    cloud_shape(d, -3, DULL)
    d.polygon([(a * S, b * S) for a, b in ((17, 17), (11, 26), (15.5, 26), (13, 31), (23, 22), (18, 22), (21, 17))], fill=GOLD)
    return im


def wind():
    im, d = new()
    for y, x0, x1, up in ((10, 4, 21, True), (16, 3, 25, True), (22, 6, 19, False)):
        line(d, [(x0, y), (x1, y)], AIR, 2.6)
        # A curl at the end of each gust.
        box = p(x1 - 3.5, y - 7, x1 + 3.5, y) if up else p(x1 - 3.5, y, x1 + 3.5, y + 7)
        d.arc(box, 180 if up else 270, 90 if up else 180, fill=AIR, width=int(2.6 * S))
    return im


ICONS = {
    "dawn": lambda: horizon(True), "day": day, "dusk": lambda: horizon(False), "night": night,
    "spring": spring, "summer": summer, "autumn": autumn, "winter": winter,
    "cloud": cloud, "rain": rain, "snow": snow, "storm": storm, "wind": wind,
    "air": air, "load": load,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, draw in ICONS.items():
        draw().resize((SIZE, SIZE), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))
    print("wrote %d icons to %s" % (len(ICONS), os.path.normpath(OUT)))


if __name__ == "__main__":
    main()
