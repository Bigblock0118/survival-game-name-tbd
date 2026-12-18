"""Field guide diagrams (preview v3): healing plants and carrying water, in the
same ink-on-parchment style as guide_art.py, which passes itself in as `g`.
No numbers with units: the guide text carries those through Units."""
import math


def pictures(g):
    W, H = g.W, g.H
    INK, SOFT, RED, GREEN = g.INK, g.SOFT, g.RED, g.GREEN
    DIRT, WOOD, BARK, PAPER = g.DIRT, g.WOOD, g.BARK, g.PAPER
    label, arrow = g.label, g.arrow
    LEAF = (96, 118, 64)
    PALE = (236, 232, 214)
    MOSS = (150, 160, 96)
    WATER = (120, 150, 164)
    HIDE = (176, 140, 100)

    def caption(d, cx, title, sub="", sub2=""):
        label(d, (cx, 430), title, 25, bold=True)
        if sub:
            label(d, (cx, 462), sub, 18, SOFT)
        if sub2:
            label(d, (cx, 488), sub2, 18, SOFT)

    # --- remedies: the four plants to know -------------------------------------
    def remedy_plants():
        im, d = g.paper(31)
        label(d, (W // 2, 40), "Healing plants: what to look for", 34, bold=True)
        gy = 380
        for x0 in (40, 330, 620, 910):
            d.line([(x0 + 10, gy), (x0 + 240, gy)], fill=SOFT, width=3)

        # yarrow: upright stem, feathery leaves, flat white flower head
        cx = 165
        d.line([(cx, gy), (cx, 150)], fill=LEAF, width=5)
        for k in range(5):
            y = gy - 30 - k * 42
            for s in (-1, 1):
                if (k + (s > 0)) % 2:
                    continue
                for j in range(9):
                    t = j / 8
                    x = cx + s * (12 + 70 * t)
                    yy = y - 18 * t
                    d.line([(x, yy - 7), (x, yy + 7)], fill=LEAF, width=2)
                d.line([(cx, y), (cx + s * 82, y - 18)], fill=LEAF, width=2)
        for k in range(26):
            a = k * 2.4
            r = 6 + (k % 7) * 9
            x, y = cx + r * math.cos(a), 140 + r * 0.32 * math.sin(a)
            d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=PALE, outline=SOFT)
        caption(d, cx, "Yarrow", "open meadow; flat white", "heads, feathery leaves")

        # plantain: low rosette of broad ribbed leaves, thin brown spikes
        cx = 455
        for a in (-150, -115, -80, -45, -10, 20):
            t = math.radians(a)
            tip = (cx + 115 * math.cos(t), gy - 10 + 60 * math.sin(t))
            mid = ((cx + tip[0]) / 2, (gy - 10 + tip[1]) / 2)
            nx, ny = -(tip[1] - (gy - 10)), tip[0] - cx
            n = math.hypot(nx, ny) or 1
            nx, ny = nx / n * 26, ny / n * 26
            d.polygon([(cx, gy - 10), (mid[0] + nx, mid[1] + ny), tip, (mid[0] - nx, mid[1] - ny)], fill=LEAF, outline=INK)
            for s in (-0.5, 0, 0.5):
                d.line([(cx, gy - 10), (mid[0] + nx * s, mid[1] + ny * s), tip], fill=(140, 156, 100), width=1)
        for sx, top in ((430, 150), (470, 175), (500, 200)):
            d.line([(sx, gy - 20), (sx, top + 60)], fill=(110, 100, 70), width=3)
            d.rounded_rectangle([sx - 6, top, sx + 6, top + 64], 6, fill=(112, 84, 56), outline=INK)
        caption(d, cx, "Broadleaf plantain", "low on damp grass near water;", "ribbed leaves, brown spikes")

        # sphagnum moss: a cushion of starry heads at the marsh edge
        cx = 745
        d.rectangle([640, gy - 6, 850, gy + 10], fill=WATER)
        d.ellipse([650, gy - 90, 840, gy + 20], fill=MOSS, outline=INK, width=3)
        for k in range(40):
            x = 670 + (k * 37) % 150
            y = gy - 70 + (k * 23) % 70
            for a in range(5):
                t = a * math.pi * 2 / 5 + k
                d.line([(x, y), (x + 9 * math.cos(t), y + 9 * math.sin(t))], fill=(110, 124, 66), width=2)
        label(d, (cx, gy - 140), "tie up with cord", 19, INK)
        label(d, (cx, gy - 114), "into a dressing", 19, INK)
        caption(d, cx, "Sphagnum moss", "the marsh round the ponds;", "a soft pad for a dressing")

        # willow: bark strips peeled from cut withies
        cx = 1035
        for k, x in enumerate((975, 1005, 1035)):
            d.line([(x, gy), (x + 24 + k * 6, 130)], fill=(140, 120, 70), width=7)
            for j in range(4):
                y = 170 + j * 45 + k * 10
                xx = x + (24 + k * 6) * (gy - y) / (gy - 130)
                d.polygon([(xx, y), (xx + 36, y - 12), (xx + 40, y - 6), (xx + 4, y + 6)], fill=LEAF, outline=INK)
        d.polygon([(1075, 300), (1150, 250), (1160, 262), (1085, 314)], fill=BARK, outline=INK)
        d.polygon([(1085, 330), (1160, 290), (1166, 302), (1093, 344)], fill=BARK, outline=INK)
        label(d, (1122, 362), "bark strips", 18, SOFT)
        caption(d, cx, "Willow bark", "comes with the withies; chew", "it, or boil it into tea")
        return im

    # --- water carriers: fill, carry, pour into a store at camp ----------------
    def water_carriers():
        im, d = g.paper(32)
        label(d, (W // 2, 40), "Carrying water to camp", 34, bold=True)
        gy = 330
        # stream on the left
        d.rectangle([30, gy - 4, 260, gy + 40], fill=WATER)
        for x in range(50, 250, 40):
            d.arc([x, gy + 4, x + 30, gy + 18], 200, 340, fill=PALE, width=2)
        label(d, (145, gy + 70), "running water", 20, SOFT)

        # carriers
        def bark_container(x, y):
            d.polygon([(x - 26, y - 50), (x + 26, y - 50), (x + 20, y), (x - 20, y)], fill=(204, 186, 150), outline=INK, width=3)
            for k in range(4):
                d.line([(x - 22 + k * 3, y - 40 + k * 10), (x + 22 - k * 3, y - 40 + k * 10)], fill=SOFT, width=1)

        def bucket(x, y):
            d.polygon([(x - 44, y - 90), (x + 44, y - 90), (x + 36, y), (x - 36, y)], fill=(196, 172, 128), outline=INK, width=3)
            d.arc([x - 44, y - 140, x + 44, y - 40], 200, 340, fill=WOOD, width=5)
            for k in range(3):
                d.line([(x - 40, y - 70 + k * 26), (x + 40, y - 70 + k * 26)], fill=BARK, width=3)

        def skin(x, y):
            d.ellipse([x - 48, y - 80, x + 48, y], fill=HIDE, outline=INK, width=3)
            d.rectangle([x - 10, y - 104, x + 10, y - 74], fill=HIDE, outline=INK, width=3)
            d.line([(x - 14, y - 92), (x + 14, y - 92)], fill=INK, width=3)

        bark_container(390, gy)
        label(d, (390, gy + 40), "bark container", 19, INK)
        label(d, (390, gy + 64), "a little", 17, SOFT)
        bucket(540, gy)
        label(d, (540, gy + 40), "bark bucket", 19, INK)
        label(d, (540, gy + 64), "far more", 17, SOFT)
        skin(690, gy)
        label(d, (690, gy + 40), "waterskin", 19, INK)
        label(d, (690, gy + 64), "far more", 17, SOFT)
        arrow(d, (250, gy - 60), (340, gy - 60), INK, 4, 14)
        label(d, (300, gy - 90), "right-click water", 18, SOFT)
        label(d, (300, gy - 114), "fill:", 18, INK, bold=True)

        # trough at camp
        tx, ty = 960, gy
        d.polygon([(tx - 150, ty - 70), (tx + 150, ty - 70), (tx + 130, ty), (tx - 130, ty)], fill=WOOD, outline=INK, width=4)
        d.polygon([(tx - 132, ty - 62), (tx + 132, ty - 62), (tx + 118, ty - 18), (tx - 118, ty - 18)], fill=WATER, outline=INK, width=2)
        d.ellipse([tx - 160, ty - 78, tx - 136, ty - 54], fill=BARK, outline=INK, width=2)
        d.ellipse([tx + 136, ty - 78, tx + 160, ty - 54], fill=BARK, outline=INK, width=2)
        label(d, (tx, ty + 40), "log trough, set down at camp", 19, INK)
        label(d, (tx, ty + 64), "a store; tubs and buckets set down work too", 17, SOFT)
        # pour / draw arrows
        arrow(d, (760, gy - 150), (880, gy - 95), GREEN, 5, 16)
        label(d, (720, gy - 170), "right-click it with a full one: pour in", 18, GREEN)
        arrow(d, (1060, gy - 95), (1130, gy - 170), RED, 5, 16)
        label(d, (1010, gy - 200), "empty one, or Shift: draw out", 18, RED)
        label(d, (W // 2, 470), "Shift+right-click anywhere else pours a container out. Two liquids never mix.", 20, INK)
        return im

    return {"remedy_plants": remedy_plants, "water_carriers": water_carriers}
