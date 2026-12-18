"""Field guide diagram (preview v5): caves, fissures and rock shelters
(2026-12-18), in the same ink-on-parchment style as guide_art.py, which passes
itself in as `g`. No numbers with units: the guide text carries those."""
import random


def pictures(g):
    W, H = g.W, g.H
    INK, SOFT, GREEN, DIRT = g.INK, g.SOFT, g.GREEN, g.DIRT
    label, arrow = g.label, g.arrow
    LIME = (196, 190, 172)
    LIME_D = (172, 166, 150)
    DARK = (44, 38, 32)
    CALCITE = (222, 210, 184)
    OCHRE = (160, 66, 40)
    BONE = (232, 224, 200)
    FIRE = [(200, 80, 30), (230, 140, 40), (240, 200, 90)]

    def caves():
        im, d = g.paper(51)
        label(d, (W // 2, 40), "Caves: where the daylight ends", 32, bold=True)
        gy = 400
        # The hill: limestone under a skin of soil, rising to the right.
        hill = [(30, gy), (30, 300), (140, 300), (140, 248), (200, 244), (330, 200), (520, 130), (760, 110), (980, 150), (1170, 220), (1170, gy)]
        d.polygon(hill, fill=LIME, outline=INK)
        d.line(hill[1:-1], fill=GREEN, width=10)
        rnd = random.Random(5)
        for _ in range(40):
            x = rnd.uniform(60, 1150)
            y = rnd.uniform(240, gy - 10)
            d.line([(x, y), (x + 30, y + 2)], fill=LIME_D, width=2)
        # The passage: in from the mouth on the slope, winding on into the hill.
        top = [(300, 222), (420, 232), (560, 246), (700, 236), (860, 250), (1000, 262)]
        bot = [(300, 300), (420, 306), (560, 316), (700, 310), (860, 322), (1000, 330)]
        poly = top + list(reversed(bot))
        d.polygon(poly, fill=DARK)
        # Daylight fades over the first steps in from the mouth.
        for k in range(14):
            x0 = 300 + k * 14
            shade = max(0.0, 1.0 - k / 12.0)
            c = tuple(int(DARK[i] + (238 - DARK[i]) * shade * 0.9) for i in range(3))
            d.rectangle([x0, 226 + k, x0 + 14, 302 + k // 2], fill=c)
        d.line(top, fill=INK, width=3)
        d.line(bot, fill=INK, width=3)
        # Torchlight deep in.
        tx, ty = 760, 290
        for r, c in ((70, (120, 92, 52)), (46, (170, 128, 70)), (26, (220, 170, 90))):
            d.ellipse([tx - r, ty - r * 0.6, tx + r, ty + r * 0.6], fill=c)
        d.line([(tx, ty + 18), (tx + 8, ty - 10)], fill=(110, 80, 50), width=5)
        for k, c in enumerate(FIRE):
            d.polygon([(tx + 2, ty - 8), (tx + 8 - k * 2, ty - 30 + k * 6), (tx + 14, ty - 8)], fill=c)
        # Formations: stalactites hang, stalagmites stand.
        for x in (600, 640, 900, 940):
            yt = 238 if x < 700 else 252
            d.polygon([(x - 7, yt + 4), (x + 7, yt + 4), (x, yt + 30)], fill=CALCITE, outline=INK)
        for x in (620, 920, 960):
            yb = 314 if x < 700 else 326
            d.polygon([(x - 8, yb), (x + 8, yb), (x, yb - 26)], fill=CALCITE, outline=INK)
        # Finds on the floor deep in: a bone, ochre.
        d.line([(820, 318), (846, 312)], fill=BONE, width=6)
        d.ellipse([872, 314, 888, 324], fill=OCHRE, outline=INK)
        # A fissure on the ridge and a rock shelter low on the slope.
        d.polygon([(1080, 186), (1092, 186), (1088, 268), (1084, 268)], fill=DARK, outline=INK)
        d.polygon([(140, 300), (140, 262), (182, 268), (192, 300)], fill=(96, 86, 74), outline=INK)
        # Labels.
        arrow(d, (230, 170), (300, 250), INK, 4, 14)
        label(d, (200, 150), "a mouth on a hillside", 20)
        label(d, (420, 360), "light fades a few steps in", 18, SOFT)
        label(d, (760, 370), "past it, only your torch", 18, SOFT)
        label(d, (620, 205), "stalactites", 18, SOFT)
        label(d, (930, 360), "bones, ochre, chert", 18, SOFT)
        label(d, (1088, 160), "a fissure", 18, SOFT)
        label(d, (115, 352), "a rock shelter", 18, SOFT)
        label(d, (W // 2, 450), "Cave air stays close to the deep ground's warmth: cool in summer, above freezing in winter,", 19)
        label(d, (W // 2, 478), "out of the wind and rain. A wide chamber dug into can still fall: mind the roof.", 19)
        return im

    return {"caves": caves}
