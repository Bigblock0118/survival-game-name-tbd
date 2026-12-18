"""Field guide diagrams (preview v4): mining and crushing (2026-12-18), in the
same ink-on-parchment style as guide_art.py, which passes itself in as `g`.
No numbers with units: the guide text carries those through Units."""
import math
import random


def pictures(g):
    W, H = g.W, g.H
    INK, SOFT, RED, GREEN = g.INK, g.SOFT, g.RED, g.GREEN
    DIRT, WOOD, BARK, STONE = g.DIRT, g.WOOD, g.BARK, g.STONE
    label, arrow = g.label, g.arrow
    ROCK = (160, 154, 144)
    ROCK_D = (128, 122, 114)
    ORE = (92, 150, 112)
    ORE_D = (64, 112, 84)
    WATER = (120, 150, 164)
    ANTLER = (200, 182, 150)
    WITHY = (128, 132, 76)
    FIRE = [(200, 80, 30), (230, 140, 40), (240, 200, 90)]

    def caption(d, cx, title, sub="", sub2=""):
        label(d, (cx, 432), title, 25, bold=True)
        if sub:
            label(d, (cx, 464), sub, 18, SOFT)
        if sub2:
            label(d, (cx, 490), sub2, 18, SOFT)

    def cracks(d, x0, y0, x1, y1, n, seed, col=INK):
        rnd = random.Random(seed)
        for _ in range(n):
            x = rnd.uniform(x0, x1)
            y = rnd.uniform(y0, y1)
            pts = [(x, y)]
            for _k in range(4):
                x += rnd.uniform(-18, 18)
                y += rnd.uniform(-16, 16)
                pts.append((x, y))
            d.line(pts, fill=col, width=2)

    def flames(d, cx, gy, w=46):
        for k, c in enumerate(FIRE):
            ww = w - k * 13
            d.polygon([(cx - ww, gy), (cx - ww * 0.4, gy - 70 + k * 12), (cx, gy - 100 + k * 22),
                       (cx + ww * 0.5, gy - 66 + k * 12), (cx + ww, gy)], fill=c)
        for k in range(4):
            d.line([(cx - 40 + k * 26, gy + 4), (cx - 20 + k * 26, gy - 10)], fill=BARK, width=7)

    # --- fire-setting and mine roofs ----------------------------------------------
    def mining():
        im, d = g.paper(41)
        label(d, (W // 2, 40), "Breaking rock: fire, water and a sound roof", 32, bold=True)
        gy = 380
        # 1. fire against the face
        d.rectangle([40, 90, 150, gy], fill=ROCK, outline=INK, width=3)
        d.line([(40, gy), (360, gy)], fill=INK, width=3)
        flames(d, 215, gy)
        for k in range(3):
            arrow(d, (170, 300 - k * 40), (150, 300 - k * 40), RED, 4, 12)
        caption(d, 200, "1. Burn a fire against it", "for hours, hard against", "the rock face")
        # 2. water on the hot rock
        x0 = 420
        d.rectangle([x0, 90, x0 + 110, gy], fill=ROCK_D, outline=INK, width=3)
        cracks(d, x0 + 6, 120, x0 + 104, gy - 10, 9, 3)
        d.line([(x0, gy), (x0 + 320, gy)], fill=INK, width=3)
        d.polygon([(x0 + 230, 180), (x0 + 290, 170), (x0 + 300, 230), (x0 + 240, 240)], fill=(196, 168, 120), outline=INK, width=3)
        for k in range(6):
            d.line([(x0 + 225, 200 + k * 4), (x0 + 140 - k * 6, 230 + k * 14)], fill=WATER, width=4)
        for k in range(5):
            x = x0 + 120 + k * 12
            d.line([(x + 4 * math.sin(t / 2.0 + k), 220 - t * 6) for t in range(10)], fill=SOFT, width=2)
        caption(d, x0 + 160, "2. Water on the hot rock", "cracks it deeper; cracked", "rock gives to an antler pick")
        # 3. roofs: a narrow drift stands, a wide one needs a frame
        x0 = 800
        d.rectangle([x0, 90, x0 + 360, gy], fill=ROCK, outline=INK, width=3)
        d.rectangle([x0 + 30, 220, x0 + 90, gy], fill=(236, 228, 206), outline=INK, width=3)
        label(d, (x0 + 60, 186), "narrow:", 17, INK)
        label(d, (x0 + 60, 206), "stands", 17, GREEN, bold=True)
        d.rectangle([x0 + 130, 220, x0 + 330, gy], fill=(236, 228, 206), outline=INK, width=3)
        for px in (x0 + 140, x0 + 306):
            d.rectangle([px, 236, px + 14, gy], fill=WOOD, outline=INK, width=2)
        d.rectangle([x0 + 134, 222, x0 + 326, 238], fill=WOOD, outline=INK, width=2)
        label(d, (x0 + 230, 180), "wide: prop the roof", 17, INK)
        label(d, (x0 + 230, 200), "with a beam frame", 17, INK)
        caption(d, x0 + 180, "3. Keep the roof up", "too wide for its rock, it creaks,", "drops grit, then falls in")
        return im

    # --- crushing, picking and washing ---------------------------------------------
    def crushing():
        im, d = g.paper(43)
        label(d, (W // 2, 40), "From ore to green grains", 34, bold=True)
        gy = 380
        # 1. crush on a stone with the maul
        cx = 190
        d.rectangle([cx - 110, gy - 40, cx + 110, gy], fill=ROCK, outline=INK, width=3)
        rnd = random.Random(5)
        for k in range(14):
            x = cx - 70 + rnd.uniform(0, 140)
            y = gy - 48 - rnd.uniform(0, 10)
            d.rectangle([x, y, x + 10, y + 8], fill=ORE if k % 3 == 0 else STONE, outline=INK)
        d.line([(cx + 40, 120), (cx + 10, 300)], fill=WITHY, width=10)
        d.rounded_rectangle([cx - 60, 270, cx + 40, 330], 14, fill=ROCK_D, outline=INK, width=3)
        d.line([(cx - 60, 300), (cx + 40, 300)], fill=WITHY, width=6)
        arrow(d, (cx + 80, 200), (cx + 50, 280), INK, 4, 14)
        caption(d, cx, "1. Crush it with a maul", "lay copper ore on a stone", "and pound it to grit")
        # 2. pick out the rich lumps
        cx = 600
        d.ellipse([cx - 120, gy - 60, cx + 120, gy + 10], fill=(176, 172, 160), outline=INK, width=3)
        for k in range(18):
            x = cx - 90 + (k * 53) % 180
            y = gy - 40 + (k * 31) % 30
            d.rectangle([x, y, x + 8, y + 6], fill=STONE, outline=SOFT)
        for x, y in ((cx - 30, gy - 120), (cx + 10, gy - 140), (cx + 40, gy - 115)):
            d.rectangle([x, y, x + 22, y + 18], fill=ORE, outline=INK, width=2)
        arrow(d, (cx, gy - 60), (cx, gy - 100), INK, 4, 14)
        caption(d, cx, "2. Pick the green lumps out", "by hand: rich ore for", "smelting later")
        # 3. wash the rest
        cx = 1000
        d.rectangle([cx - 160, gy - 30, cx + 160, gy + 10], fill=WATER)
        d.chord([cx - 110, gy - 120, cx + 110, gy - 10], 0, 180, fill=(170, 130, 90), outline=INK, width=3)
        for k in range(8):
            d.ellipse([cx - 40 + k * 10, gy - 70 + (k % 2) * 6, cx - 32 + k * 10, gy - 62 + (k % 2) * 6], fill=ORE_D)
        for k in range(4):
            arrow(d, (cx - 100 + k * 50, gy - 130), (cx - 70 + k * 50, gy - 150), SOFT, 3, 10)
        caption(d, cx, "3. Wash the crushed ore", "in a pan or a plank sluice:", "the grey grit washes away")
        return im

    return {"mining": mining, "crushing": crushing}
