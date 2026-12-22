"""Field guide diagram (preview v11): the sickle (Block, 2026-12-22,
question 2046), in the same ink-on-parchment style as guide_art.py, which
passes itself in as `g`: how it is made (a straight haft, a groove cut along
one edge, pitch in the groove, three flakes pressed in) and what one stroke
does (a sweep across three stands, seen from above).
No numbers with units: the guide text carries those through Units."""
import math
import random


def pictures(g):
    W = g.W
    INK, SOFT, RED = g.INK, g.SOFT, g.RED
    label, arrow, step_num = g.label, g.arrow, g.step_num
    WOOD = (176, 140, 96)
    WOOD_D = (138, 104, 66)
    PITCH = (52, 40, 32)
    FLINT = (92, 88, 96)
    FLINT_L = (138, 134, 144)
    GRAIN = (196, 170, 100)
    GRAIN_D = (150, 126, 70)
    STALK = (120, 126, 70)
    GROUND = (168, 150, 112)

    def haft(d, x0, y0, x1, th=13):
        # a straight haft, the grip end wrapped
        d.rectangle([x0, y0 - th, x1, y0 + th], fill=WOOD, outline=INK, width=2)
        for x in range(x0 + 14, x1 - 14, 34):
            d.line([(x, y0 - th + 3), (x + 10, y0 + th - 3)], fill=WOOD_D, width=1)
        d.rectangle([x0, y0 - th, x0 + 48, y0 + th], fill=WOOD_D, outline=INK, width=2)
        for x in range(x0 + 6, x0 + 46, 8):
            d.line([(x, y0 - th), (x + 4, y0 + th)], fill=INK, width=1)

    def groove(d, x0, x1, y, fill=None):
        d.rectangle([x0, y - 4, x1, y + 4], fill=fill or WOOD_D, outline=INK, width=1)

    def flake(d, cx, cy, s=1.0, rot=0.0):
        # a sharp flake, its straight back down in the groove, its edge out
        pts = [(-30, 6), (-24, -10), (-8, -18), (12, -17), (28, -8), (32, 6)]
        c, sn = math.cos(rot), math.sin(rot)
        out = [(cx + (x * c - y * sn) * s, cy + (x * sn + y * c) * s) for x, y in pts]
        d.polygon(out, fill=FLINT, outline=INK)
        # ripples near the edge
        for k in (0.55, 0.8):
            a = [(cx + (x * k * c - (y * k + 3) * sn) * s, cy + (x * k * sn + (y * k + 3) * c) * s) for x, y in pts[1:5]]
            d.line(a, fill=FLINT_L, width=2)

    def made():
        """Left: the four steps, one under the other."""
        im, d = g.paper(111)
        label(d, (W // 2, 38), "The sickle: three flakes set in pitch along a haft, and a sweep of stands", 28, bold=True)
        d.line([(600, 76), (600, 490)], fill=SOFT, width=2)
        x0, x1 = 90, 520
        rows = [(118, "Carve a stick into a straight haft"), (210, "Cut a groove along one edge"),
                (302, "Fill the groove with warm pitch"), (396, "Press in three flakes: the pitch holds them")]
        for i, (y, txt) in enumerate(rows):
            step_num(d, (44, y), i + 1)
            yy = y + 6
            label(d, (x0, y - 34) if i < 3 else (x0, y + 44), txt, 19, INK, anchor="lm")
            haft(d, x0, yy, x1)
            if i >= 1:
                groove(d, x0 + 150, x1 - 10, yy - 13, PITCH if i >= 2 else None)
            if i == 1:
                arrow(d, (x0 + 260, yy - 50), (x0 + 260, yy - 22), RED, 4, 12)
        # the flakes in their row along the groove, the third still going in
        y = rows[3][0] + 6 - 13
        flake(d, x0 + 200, y - 10, 1.0)
        flake(d, x0 + 268, y - 10, 1.0)
        flake(d, x0 + 336, y - 40, 1.0, -0.15)
        arrow(d, (x0 + 336, y - 70), (x0 + 336, y - 46), RED, 4, 12)
        sweep(d)
        return im

    def stand(d, rnd, cx, cy, cut=False):
        # one stand of grain seen from above: a clump of ears on stalks
        d.ellipse([cx - 52, cy - 52, cx + 52, cy + 52], outline=SOFT, width=1)
        for _ in range(22):
            a = rnd.uniform(0, math.tau)
            r = rnd.uniform(0, 40)
            x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
            if cut:
                d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=STALK, outline=INK)   # stubble
            else:
                ang = rnd.uniform(0, math.tau)
                ex, ey = x + math.cos(ang) * 12, y + math.sin(ang) * 12
                d.line([(x, y), (ex, ey)], fill=STALK, width=2)
                d.ellipse([ex - 5, ey - 3, ex + 5, ey + 3], fill=GRAIN, outline=GRAIN_D)

    def sweep(d):
        """Right: three stands in a row, the player below, the arc of one stroke."""
        rnd = random.Random(2046)
        cx, cy = 900, 250
        d.rectangle([640, 92, 1160, 440], fill=GROUND, outline=INK, width=2)
        for i, dx in enumerate((-150, 0, 150)):
            stand(d, rnd, cx + dx, cy, cut=False)
        # the player, seen from above, facing the middle stand
        px, py = cx, 400
        d.ellipse([px - 18, py - 18, px + 18, py + 18], fill=(150, 112, 80), outline=INK, width=2)
        d.polygon([(px, py - 34), (px - 9, py - 18), (px + 9, py - 18)], fill=INK)
        # the stroke: an arc round the player, through the base of all three
        rx, ry = 215, 150
        box = [px - rx, py - ry, px + rx, py + ry]
        d.arc(box, 203, 337, fill=RED, width=6)
        ang = math.radians(337)
        ex, ey = px + rx * math.cos(ang), py + ry * math.sin(ang)
        arrow(d, (ex - 16, ey - 8), (ex + 3, ey + 4), RED, 6, 18)
        label(d, (cx, 470), "one stroke takes the stand you aim at and the ones beside it", 18, INK)
        label(d, (cx, 497), "ripe ears are cut cleanly and kept: none shatter", 16, SOFT)

    return {"sickle": made}
