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

    # --- birch sap: spout in the trunk, container hung under it ----------------
    def sap_tapping():
        im, d = g.paper(33)
        label(d, (W // 2, 40), "Tapping a birch in early spring", 34, bold=True)
        BIRCH = (232, 228, 214)
        gy = 420
        # 1. carve a spout
        cx = 170
        d.rounded_rectangle([cx - 80, 200, cx + 80, 222], 8, fill=WOOD, outline=INK, width=3)
        d.polygon([(cx + 80, 204), (cx + 110, 211), (cx + 80, 218)], fill=WOOD, outline=INK)
        d.line([(cx - 70, 211), (cx + 95, 211)], fill=BARK, width=3)
        label(d, (cx, 260), "a stick carved into", 19, SOFT)
        label(d, (cx, 284), "a sap spout", 19, SOFT)
        caption(d, cx, "1. Carve a spout", "carry an awl, flake", "or knife to bore")
        # 2/3. the tapped tree
        tx = 600
        d.rectangle([tx - 70, 70, tx + 70, gy], fill=BIRCH, outline=INK, width=4)
        for k, y in enumerate(range(95, gy - 10, 38)):
            x0 = tx - 60 + (k * 37) % 70
            d.line([(x0, y), (x0 + 28 + (k % 3) * 10, y)], fill=INK, width=4)
        d.line([(30, gy), (W - 30, gy)], fill=SOFT, width=3)
        # spout and drip
        sy = 230
        d.ellipse([tx + 60, sy - 8, tx + 76, sy + 8], fill=(120, 90, 60), outline=INK)
        d.polygon([(tx + 70, sy - 6), (tx + 150, sy + 6), (tx + 150, sy + 14), (tx + 70, sy + 8)], fill=WOOD, outline=INK, width=2)
        for k in range(3):
            y = sy + 30 + k * 22
            d.ellipse([tx + 144, y, tx + 152, y + 12], fill=(170, 196, 206), outline=SOFT)
        # hanging container
        cy = 340
        d.line([(tx + 70, sy + 40), (tx + 120, cy - 50)], fill=BARK, width=3)
        d.line([(tx + 70, sy + 40), (tx + 180, cy - 50)], fill=BARK, width=3)
        d.polygon([(tx + 100, cy - 50), (tx + 200, cy - 50), (tx + 190, cy + 20), (tx + 110, cy + 20)], fill=(204, 186, 150), outline=INK, width=3)
        d.rectangle([tx + 108, cy - 40, tx + 192, cy - 30], fill=(170, 196, 206))
        label(d, (tx - 100, sy), "2. right-click the", 19, INK, anchor="rm")
        label(d, (tx - 100, sy + 24), "spout onto a birch", 19, INK, anchor="rm")
        label(d, (tx - 100, cy - 10), "3. right-click an empty", 19, INK, anchor="rm")
        label(d, (tx - 100, cy + 14), "container onto the tree", 19, INK, anchor="rm")
        label(d, (tx + 215, cy - 10), "sap drips in", 19, SOFT, anchor="lm")
        label(d, (tx + 215, cy + 14), "until the bore heals", 19, SOFT, anchor="lm")
        label(d, (tx + 215, sy - 30), "E takes the container down,", 18, INK, anchor="lm")
        label(d, (tx + 215, sy - 6), "E again pulls the spout", 18, INK, anchor="lm")
        # 4. boil down
        bx = 1060
        d.polygon([(bx - 50, 300), (bx + 50, 300), (bx + 40, 370), (bx - 40, 370)], fill=(150, 112, 80), outline=INK, width=3)
        for k, c in enumerate([(200, 80, 30), (230, 140, 40), (240, 200, 90)]):
            w = 50 - k * 14
            d.polygon([(bx - w, gy - 5), (bx, 375 - k * 6), (bx + w, gy - 5)], fill=c)
        for k in range(3):
            x = bx - 24 + k * 24
            d.line([(x + 6 * math.sin(t / 3.0), 290 - t * 4) for t in range(12)], fill=SOFT, width=2)
        caption(d, bx, "4. Boil it down", "keep pouring sap in;", "syrup is what is left")
        return im

    # --- fireclay and the crucible: 2 clay to 1 grog, a thick little cup --------
    def fireclay():
        im, d = g.paper(34)
        label(d, (W // 2, 40), "Fireclay and the crucible", 34, bold=True)
        CLAY = (150, 150, 144)
        FCLAY = (178, 170, 154)
        GROG = (176, 100, 66)
        FIRED = (214, 180, 140)
        gy = 360
        for x0 in (40, 330, 620, 910):
            d.line([(x0 + 10, gy), (x0 + 240, gy)], fill=SOFT, width=3)

        def lump(cx, cy, w, h, col, specks=0, seed=1):
            d.ellipse([cx - w, cy - h, cx + w, cy + h // 3], fill=col, outline=INK, width=3)
            for k in range(specks):
                a = (seed * 7 + k * 2.3)
                r = (0.25 + 0.6 * ((k * 37 + seed) % 10) / 10)
                x = cx + w * r * math.cos(a) * 0.85
                y = cy - h * 0.35 + h * 0.45 * r * math.sin(a)
                d.rectangle([x - 4, y - 4, x + 4, y + 4], fill=GROG)

        # 1. two clay and one grog
        cx = 165
        lump(cx - 55, gy - 30, 46, 40, CLAY)
        lump(cx + 40, gy - 30, 46, 40, CLAY)
        for row, n in enumerate((7, 5, 3, 1)):   # a stepped heap of grog
            for k in range(n):
                x = cx - n * 7 + k * 14
                y = gy - 92 - row * 13
                d.rectangle([x, y, x + 14, y + 13], fill=GROG, outline=INK)
        label(d, (cx, gy - 175), "2 clay  :  1 grog", 24, RED, bold=True)
        caption(d, cx, "1. Measure it out", "two lumps of clay,", "one of grog")
        arrow(d, (290, gy - 60), (345, gy - 60), INK, 5, 16)

        # 2. knead into fireclay
        cx = 455
        lump(cx - 50, gy - 30, 46, 40, FCLAY, 9, 2)
        lump(cx + 48, gy - 30, 46, 40, FCLAY, 9, 5)
        label(d, (cx, gy - 130), "knead until the grog", 19, SOFT)
        label(d, (cx, gy - 106), "is even all through", 19, SOFT)
        caption(d, cx, "2. Knead fireclay", "it makes two lumps;", "no other temper needed")
        arrow(d, (580, gy - 60), (635, gy - 60), INK, 5, 16)

        # 3. the crucible, cut away: thick walls, heavy floor, a lip
        cx = 745
        top, bot = gy - 150, gy - 6
        d.polygon([(cx - 95, top), (cx - 52, top), (cx - 52, bot - 48), (cx + 48, bot - 48), (cx + 48, top + 26),
                   (cx + 112, top + 20), (cx + 112, top + 38), (cx + 92, top + 42), (cx + 92, bot), (cx - 75, bot),
                   (cx - 95, bot - 20)], fill=FCLAY, outline=INK)
        for k in range(10):
            x = cx - 80 + (k * 53) % 165
            y = top + 20 + (k * 29) % 110
            if cx - 52 < x < cx + 48 and y < bot - 48:
                continue
            d.rectangle([x - 3, y - 3, x + 3, y + 3], fill=GROG)
        label(d, (cx - 74, top - 22), "thick walls", 18, SOFT)
        label(d, (cx + 118, top + 6), "lip", 18, SOFT, anchor="lm")
        label(d, (cx + 8, bot - 24), "heavy floor", 18, INK)
        caption(d, cx, "3. Coil a crucible", "from one fireclay,", "like a small pot")
        arrow(d, (870, gy - 60), (925, gy - 60), INK, 5, 16)

        # 4. dry and fire it hot
        bx = 1035
        d.polygon([(bx - 52, gy - 120), (bx + 52, gy - 120), (bx + 48, gy - 40), (bx - 48, gy - 40)], fill=FIRED, outline=INK, width=3)
        d.rectangle([bx - 36, gy - 120, bx + 36, gy - 100], fill=(140, 110, 84))
        for k, c in enumerate([(200, 80, 30), (230, 140, 40), (240, 200, 90)]):
            w = 70 - k * 18
            d.polygon([(bx - w, gy - 4), (bx, gy - 60 - k * 8), (bx + w, gy - 4)], fill=c)
        label(d, (bx, gy - 174), "dry, then pit-fire over", 19, SOFT)
        label(d, (bx, gy - 150), "seasoned wood or charcoal", 19, SOFT)
        caption(d, bx, "4. Fire it hard", "it waits for", "melting copper")
        return im


    # --- mushrooms: what tells the look-alikes apart (Block, 2026-12-22) ------
    def mushroom_lookalikes():
        im, d = g.paper(37)
        label(d, (W // 2, 40), "Look-alike mushrooms: look underneath", 34, bold=True)
        gy = 330
        WHITE = (244, 240, 228)
        PINK = (176, 112, 104)
        BROWNG = (120, 80, 64)
        OLIVE = (186, 192, 136)
        YOLK = (232, 172, 44)
        ORANGE = (224, 112, 30)
        DARKOR = (160, 72, 24)
        MOREL = (176, 146, 100)
        PIT = (100, 78, 52)
        FALSE = (140, 64, 46)
        FOLD = (96, 40, 30)
        for x0 in (30, 430, 830):
            d.line([(x0 + 10, gy), (x0 + 330, gy)], fill=SOFT, width=3)
            d.line([(x0 + 175, gy - 230), (x0 + 175, gy + 10)], fill=SOFT, width=1)

        def gilled(cx, cap, gill, stem_h, ring=None, cup=False, bulb=False):
            top = gy - stem_h
            d.polygon([(cx - 12, gy - 6), (cx - 10, top), (cx + 10, top), (cx + 12, gy - 6)], fill=WHITE, outline=INK)
            if bulb:
                d.ellipse([cx - 26, gy - 40, cx + 26, gy - 2], fill=WHITE, outline=INK)
            if cup:   # the torn sac round the foot
                d.polygon([(cx - 32, gy), (cx - 30, gy - 34), (cx - 18, gy - 20), (cx + 18, gy - 20), (cx + 30, gy - 34), (cx + 32, gy)], fill=WHITE, outline=INK)
            if ring:   # a skirt hanging from the stem
                ry = top + 18
                d.polygon([(cx - 10, ry), (cx + 10, ry), (cx + 26, ry + ring), (cx - 26, ry + ring)], fill=WHITE, outline=INK)
            # the cap, cut away to show the gills under it
            d.pieslice([cx - 70, top - 64, cx + 70, top + 40], 180, 360, fill=cap, outline=INK, width=3)
            d.rectangle([cx - 66, top - 13, cx + 66, top - 1], fill=gill, outline=INK)
            for k in range(-60, 61, 8):
                d.line([(cx + k, top - 12), (cx + k, top - 2)], fill=INK, width=1)

        def funnel(cx, cap, under, ridges, mid=None):
            top = gy - 70
            d.polygon([(cx - 70, top - 30), (cx + 70, top - 30), (cx + 10, top + 10), (cx + 8, gy - 4), (cx - 8, gy - 4), (cx - 10, top + 10)], fill=under, outline=INK)
            d.ellipse([cx - 72, top - 44, cx + 72, top - 16], fill=cap, outline=INK, width=3)
            if mid:
                d.ellipse([cx - 22, top - 36, cx + 22, top - 24], fill=mid)
            for k in range(-5, 6):
                x1 = cx + k * 12
                if ridges:   # blunt, forked folds running down the stem
                    d.line([(x1, top - 28), (cx + k * 2, top + 30)], fill=INK, width=3)
                    if k % 2 == 0:
                        d.line([(x1 + (k * 12 - k * 2) * 0.3, top - 10), (x1 + 6, top - 26)], fill=INK, width=2)
                else:   # thin, crowded true gills that stop short
                    for j in (-3, 0, 3):
                        d.line([(x1 + j, top - 28), (cx + k * 5 + j * 0.5, top + 2)], fill=INK, width=1)

        def cone(cx, cap, mark, folded):
            d.rectangle([cx - 16, gy - 70, cx + 16, gy - 4], fill=WHITE, outline=INK)
            if folded:
                for (dx, dy, r) in ((-30, -110, 34), (28, -112, 34), (0, -140, 34), (-14, -88, 28), (18, -86, 28)):
                    d.ellipse([cx + dx - r, gy + dy - r, cx + dx + r, gy + dy + r], fill=cap, outline=INK, width=2)
                    d.arc([cx + dx - r * 0.6, gy + dy - r * 0.5, cx + dx + r * 0.6, gy + dy + r * 0.5], 200, 340, fill=mark, width=3)
            else:
                d.polygon([(cx - 40, gy - 66), (cx, gy - 220), (cx + 40, gy - 66)], fill=cap, outline=INK)
                for row in range(6):
                    y = gy - 80 - row * 22
                    half = 34 - row * 6
                    for k in range(-2, 3):
                        x = cx + k * half * 0.4
                        d.ellipse([x - 6, y - 7, x + 6, y + 7], fill=mark)

        # pair 1: field mushroom and death cap
        gilled(115, WHITE, PINK, 90, ring=8)
        gilled(285, OLIVE, WHITE, 140, ring=26, cup=True, bulb=True)
        caption2 = [(115, "Field mushroom", "pink-brown gills", "plain foot"), (285, "Death cap", "white gills, skirt", "bulb in a cup")]
        # pair 2: chanterelle and false chanterelle
        funnel(515, YOLK, YOLK, True)
        funnel(685, ORANGE, ORANGE, False, mid=DARKOR)
        caption2 += [(515, "Chanterelle", "blunt forked folds", "down the stem"), (685, "False chanterelle", "thin crowded gills", "darker middle")]
        # pair 3: morel and false morel
        cone(915, MOREL, PIT, False)
        cone(1085, FALSE, FOLD, True)
        caption2 += [(915, "Morel", "honeycomb pits", "hollow inside"), (1085, "False morel", "brain-like folds", "cottony inside")]
        for cx, t, a, b in caption2:
            label(d, (cx, 370), t, 19, bold=True)
            label(d, (cx, 402), a, 16, SOFT)
            label(d, (cx, 426), b, 16, SOFT)
        for cx, t in ((200, "safe  |  deadly"), (600, "safe  |  upsets the stomach"), (1000, "safe cooked  |  poisonous")):
            label(d, (cx, 478), t, 19, RED)
        return im

    return {"remedy_plants": remedy_plants, "water_carriers": water_carriers, "sap_tapping": sap_tapping, "fireclay": fireclay, "mushroom_lookalikes": mushroom_lookalikes}
