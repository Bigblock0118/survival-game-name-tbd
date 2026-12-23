"""Field guide diagrams (preview v12): pictures for six of the most-read
pages that had none (Block, 2026-12-23, question 3007): where to find things,
first shelters, the updraft kiln and lime, rope ladders, bridges and hoists,
bees and honey, and berry juice.
Same ink-on-parchment style as guide_art.py, which passes itself in as `g`.
No numbers with units: the guide text carries those through Units."""
import math


def pictures(g):
    W = g.W
    INK, SOFT, RED, GREEN = g.INK, g.SOFT, g.RED, g.GREEN
    DIRT, WOOD, BARK, PAPER, STONE = g.DIRT, g.WOOD, g.BARK, g.PAPER, g.STONE
    label, arrow, step_num = g.label, g.arrow, g.step_num
    GRASS = (112, 124, 74)
    LEAF = (96, 118, 64)
    PINE = (70, 96, 70)
    WATER = (120, 150, 164)
    PALE = (226, 222, 204)
    LIME = (214, 206, 180)
    BRICK = (176, 120, 84)
    BRICK_D = (140, 92, 62)
    CLAY = (168, 130, 96)
    FIRE = (214, 120, 48)
    FLAME = (236, 186, 76)
    HONEY = (204, 150, 52)
    BERRY = (150, 40, 60)
    ELDER = (84, 48, 92)
    ROPE = (178, 150, 100)
    CLOTH = (214, 200, 168)

    def caption(d, cx, title, sub="", sub2=""):
        label(d, (cx, 430), title, 25, bold=True)
        if sub:
            label(d, (cx, 462), sub, 18, SOFT)
        if sub2:
            label(d, (cx, 488), sub2, 18, SOFT)

    def stick(d, a, b, w=8, fill=WOOD):
        d.line([a, b], fill=INK, width=w + 4)
        d.line([a, b], fill=fill, width=w)

    def ground(d, x0, x1, gy, top=GRASS):
        d.rectangle([x0, gy, x1, gy + 40], fill=DIRT)
        d.rectangle([x0, gy - 8, x1, gy], fill=top)
        d.line([(x0, gy), (x1, gy)], fill=INK, width=3)

    def leafy(d, x, gy, h=150, r=55, trunk=WOOD):
        d.rectangle([x - 9, gy - h + r, x + 9, gy], fill=trunk, outline=INK, width=2)
        for dx, dy, rr in ((0, 0, r), (-r * 0.6, r * 0.35, r * 0.7), (r * 0.6, r * 0.35, r * 0.7)):
            cx, cy = x + dx, gy - h + dy
            d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=LEAF, outline=INK, width=2)

    def conifer(d, x, gy, h=150):
        d.rectangle([x - 6, gy - 30, x + 6, gy], fill=BARK, outline=INK, width=2)
        for k in range(3):
            top = gy - h + k * h * 0.25
            w = 26 + k * 16
            d.polygon([(x, top), (x - w, top + h * 0.42), (x + w, top + h * 0.42)], fill=PINE, outline=INK)

    def pebble(d, x, y, r=9, fill=STONE):
        d.ellipse([x - r, y - r * 0.7, x + r, y + r * 0.7], fill=fill, outline=INK, width=2)

    def pot(d, cx, by, w=34, h=44, fill=CLAY):
        d.polygon([(cx - w * 0.4, by), (cx - w * 0.6, by - h * 0.55), (cx - w * 0.36, by - h),
                   (cx + w * 0.36, by - h), (cx + w * 0.6, by - h * 0.55), (cx + w * 0.4, by)], fill=fill, outline=INK)

    def flames(d, cx, by, w=40):
        d.polygon([(cx - w, by), (cx - w * 0.5, by - 34), (cx - w * 0.2, by - 14), (cx, by - 52),
                   (cx + w * 0.25, by - 16), (cx + w * 0.55, by - 38), (cx + w, by)], fill=FIRE, outline=INK)
        d.polygon([(cx - w * 0.5, by), (cx - w * 0.15, by - 22), (cx + w * 0.1, by - 30), (cx + w * 0.4, by)], fill=FLAME)

    def tub(d, cx, by, w=110, h=50, liquid=None):
        d.polygon([(cx - w / 2, by - h), (cx + w / 2, by - h), (cx + w / 2 - 10, by), (cx - w / 2 + 10, by)], fill=BARK, outline=INK)
        if liquid:
            d.polygon([(cx - w / 2 + 6, by - h + 14), (cx + w / 2 - 6, by - h + 14), (cx + w / 2 - 12, by - 6), (cx - w / 2 + 12, by - 6)], fill=liquid)
        d.ellipse([cx - w / 2, by - h - 8, cx + w / 2, by - h + 8], outline=INK, width=3)

    # --- where to find things: one walk across the land ------------------------------------
    def finding():
        im, d = g.paper(121)
        label(d, (W // 2, 36), "Where to find things: a walk across the land", 32, bold=True)
        gy = 330
        # ground line: hills on the left falling to the river, an outcrop, then the plain
        prof = [(20, 236), (150, 244), (250, 280), (330, gy), (560, gy), (600, gy + 18), (700, gy + 18), (740, gy),
                (800, gy), (820, 250), (900, 245), (930, gy), (1180, gy)]
        poly = prof + [(1180, 400), (20, 400)]
        d.polygon(poly, fill=DIRT)
        d.line(prof, fill=INK, width=3)
        # spring pool in the hills and the stream running down
        d.ellipse([168, 238, 228, 254], fill=WATER, outline=INK, width=2)
        d.line([(228, 252), (260, 284), (300, 310), (330, gy - 2)], fill=WATER, width=6)
        for x, y in ((60, 238), (110, 242), (276, 296)):
            conifer(d, x, y + 4, 86)
        # forest
        leafy(d, 380, gy, 128, 40)
        leafy(d, 470, gy, 120, 38, (196, 190, 176))      # birch
        d.ellipse([376, gy - 62, 386, gy - 38], fill=INK)   # bee hollow in the oak
        d.rounded_rectangle([500, gy - 18, 590, gy - 2], 6, fill=BARK, outline=INK, width=2)   # fallen log
        for x in (420, 440, 530):
            d.line([(x, gy - 4), (x + 18, gy - 10)], fill=WOOD, width=4)
        # river: water, gravel banks, cattails
        d.rectangle([602, gy + 2, 698, gy + 18], fill=WATER)
        for x in (572, 584, 712, 726):
            pebble(d, x, gy - 4, 7)
        for x in (612, 690):
            d.line([(x, gy + 6), (x, gy - 40)], fill=GREEN, width=3)
            d.rounded_rectangle([x - 4, gy - 52, x + 4, gy - 30], 4, fill=(112, 76, 50))
        # limestone outcrop with chert stones, pyrite and ochre at its foot
        d.polygon([(800, gy), (820, 250), (900, 245), (930, gy)], fill=LIME, outline=INK)
        for y in (268, 290, 312):
            d.line([(818, y), (912, y + 4)], fill=SOFT, width=2)
        pebble(d, 790, gy - 6, 8, (92, 88, 96))
        pebble(d, 944, gy - 6, 8, (92, 88, 96))
        d.ellipse([952, gy - 12, 966, gy - 2], fill=(180, 160, 70), outline=INK)
        d.ellipse([970, gy - 12, 986, gy - 2], fill=(170, 70, 50), outline=INK)
        # open plain: tall grass and a bramble
        for x in range(1010, 1170, 14):
            d.line([(x, gy), (x + 4, gy - 30 - (x % 3) * 8)], fill=GRASS, width=3)
        d.ellipse([1060, gy - 40, 1110, gy - 4], fill=LEAF, outline=INK, width=2)
        for bx, by in ((1072, gy - 26), (1090, gy - 18), (1098, gy - 30)):
            d.ellipse([bx - 4, by - 4, bx + 4, by + 4], fill=BERRY)
        # zone names and what is there
        zones = [(150, "Conifer hills", "springs, pine resin,", "thin soil over rock"),
                 (460, "Forest", "sticks, dry logs, bees,", "hoof fungus, acorns"),
                 (650, "River banks", "hammerstones, gravel,", "cattails, shellfish"),
                 (870, "Pale outcrops", "chert stones, pyrite,", "red ochre, drawings"),
                 (1095, "Open plain", "tall grass, berries,", "nests by the water")]
        for cx, t, a, b in zones:
            label(d, (cx, 96), t, 21, bold=True)
            label(d, (cx, 122), a, 16, SOFT)
            label(d, (cx, 142), b, 16, SOFT)
        label(d, (W // 2, 440), "Follow water downhill and it always leads to a lake.", 22, bold=True)
        label(d, (W // 2, 474), "Chert washes down onto the banks too; old camps lie anywhere.", 18, SOFT)
        return im

    # --- first shelters: lean-to, tamping, walls ---------------------------------------
    def first_shelters():
        im, d = g.paper(122)
        label(d, (W // 2, 40), "First shelters: no felled tree, no spade", 34, bold=True)
        gy = 360
        # 1. Lean-to of pole uprights and a bough roof
        cx = 210
        ground(d, 40, 380, gy)
        top = (cx - 100, gy - 170)
        foot = (cx + 140, gy)
        stick(d, (cx - 100, gy), top, 7)                    # pole upright
        stick(d, (cx - 120, gy - 160), foot, 6)             # rafter down to the ground behind
        ln = math.hypot(foot[0] - top[0], foot[1] - top[1])
        ux, uy = (foot[0] - top[0]) / ln, (foot[1] - top[1]) / ln
        nx, ny = uy, -ux                                    # the side facing up
        for k in range(7):
            t = (k + 0.5) / 7
            x = top[0] + (foot[0] - top[0]) * t + nx * 12
            y = top[1] + (foot[1] - top[1]) * t + ny * 12
            pts = [(x - ux * 42, y - uy * 42), (x + nx * 12, y + ny * 12), (x + ux * 42, y + uy * 42), (x - nx * 10, y - ny * 10)]
            d.polygon(pts, fill=PINE, outline=INK)
            d.line([pts[0], pts[2]], fill=(98, 130, 90), width=2)
        label(d, (cx - 112, gy - 96), "pole", 16, SOFT, anchor="rm")
        label(d, (cx - 112, gy - 76), "upright", 16, SOFT, anchor="rm")
        label(d, (cx + 80, gy - 160), "boughs on a rafter", 16, SOFT)
        caption(d, cx, "1. Poles and boughs", "lop boughs with a flake;", "lay them on as a roof")
        # 2. Tamping: a rammer over a loose cell, then packed earth
        cx = 600
        ground(d, 420, 780, gy)
        for k in range(2):
            x0 = cx - 90 + k * 110
            d.rectangle([x0, gy - 50, x0 + 70, gy], fill=DIRT if k else (160, 124, 90), outline=INK, width=3)
            if not k:
                for j in range(10):
                    pebble(d, x0 + 8 + (j * 23) % 60, gy - 8 - (j * 17) % 38, 5, (120, 90, 60))
            else:
                for y in range(gy - 42, gy, 10):
                    d.line([(x0 + 4, y), (x0 + 66, y)], fill=(112, 82, 56), width=2)
        stick(d, (cx - 55, gy - 70), (cx - 55, gy - 230), 10)
        d.rectangle([cx - 80, gy - 78, cx - 30, gy - 58], fill=WOOD, outline=INK, width=3)
        stick(d, (cx - 85, gy - 190), (cx - 25, gy - 190), 5)
        arrow(d, (cx - 110, gy - 210), (cx - 110, gy - 110), RED, 5, 16)
        label(d, (cx - 55, gy + 22), "loose", 16, PAPER)
        label(d, (cx + 55, gy + 22), "packed", 16, PAPER)
        caption(d, cx, "2. Tamp loose earth", "a pole, raw timber or a rammer:", "packed earth stands")
        # 3. Walls: dry stone with moss in the joints, daubed wattle, a log wall
        cx = 990
        ground(d, 820, 1160, gy)
        for row in range(3):
            for k in range(4):
                x0 = 838 + k * 40 + (row % 2) * 20
                y0 = gy - 30 - row * 30
                d.rounded_rectangle([x0, y0, x0 + 38, y0 + 28], 8, fill=STONE, outline=INK, width=2)
        for x in (876, 916, 896):
            d.ellipse([x - 4, gy - 64, x + 4, gy - 56], fill=(150, 160, 96))
        d.rectangle([1030, gy - 150, 1080, gy], fill=CLAY, outline=INK, width=3)
        for y in range(gy - 140, gy, 20):
            d.line([(1034, y), (1076, y + 8)], fill=(140, 104, 72), width=2)
        for k in range(5):
            y0 = gy - 30 - k * 30
            d.rounded_rectangle([1090, y0, 1150, y0 + 28], 12, fill=WOOD, outline=INK, width=2)
            d.line([(1094, y0 + 28), (1146, y0 + 28)], fill=(150, 160, 96), width=4)
        label(d, (878, gy - 120), "dry stone", 16, SOFT)
        label(d, (1055, gy - 166), "daub", 16, SOFT)
        label(d, (1120, gy - 166), "log wall", 16, SOFT)
        caption(d, cx, "3. Walls that hold heat", "moss or daub packs the gaps;", "cob goes up cell by cell")
        return im

    # --- the updraft kiln, and lime from it ---------------------------------------------
    def kiln():
        im, d = g.paper(123)
        label(d, (W // 2, 40), "The updraft kiln (cut open), and what lime makes", 32, bold=True)
        gy = 420
        cx = 300
        d.line([(60, gy), (560, gy)], fill=INK, width=3)
        # firebox
        d.rectangle([cx - 150, gy - 100, cx + 150, gy], fill=(96, 72, 56))
        for x0 in (cx - 170, cx + 150):
            for y in range(gy - 100, gy, 25):
                d.rectangle([x0, y, x0 + 20, y + 25], fill=BRICK, outline=INK)
        d.rectangle([cx - 200, gy - 60, cx - 170, gy], fill=PAPER, outline=INK, width=2)
        flames(d, cx, gy - 6, 80)
        # pierced floor
        d.rectangle([cx - 170, gy - 118, cx + 170, gy - 100], fill=BRICK, outline=INK, width=2)
        for x in range(cx - 140, cx + 150, 40):
            d.rectangle([x, gy - 118, x + 12, gy - 100], fill=(96, 72, 56))
        # chamber walls and dome
        for x0 in (cx - 170, cx + 150):
            for y in range(gy - 218, gy - 118, 25):
                d.rectangle([x0, y, x0 + 20, y + 25], fill=BRICK, outline=INK)
        d.chord([cx - 170, gy - 300, cx + 170, gy - 136], 180, 360, fill=BRICK_D, outline=INK, width=3)
        d.chord([cx - 150, gy - 282, cx + 150, gy - 154], 180, 360, fill=(240, 226, 196))
        d.rectangle([cx - 150, gy - 218, cx + 150, gy - 118], fill=(240, 226, 196))
        d.rectangle([cx - 18, gy - 314, cx + 18, gy - 294], fill=BRICK, outline=INK, width=2)
        # the load: pots and limestone
        for x in (cx - 100, cx - 40, cx + 80):
            pot(d, x, gy - 120)
        for x in (cx + 20, cx + 130):
            d.polygon([(x - 20, gy - 120), (x - 14, gy - 144), (x + 10, gy - 150), (x + 20, gy - 122)], fill=LIME, outline=INK)
        # heat rising
        for x in (cx - 120, cx, cx + 110):
            arrow(d, (x, gy - 70), (x, gy - 196), RED, 3, 12)
        arrow(d, (cx, gy - 316), (cx, gy - 344), (150, 140, 130), 4, 12)
        label(d, (cx - 214, gy - 30), "stoke", 16, SOFT, anchor="rm")
        label(d, (cx - 214, gy - 10), "hole", 16, SOFT, anchor="rm")
        label(d, (cx + 182, gy - 50), "firebox", 18, SOFT, anchor="lm")
        label(d, (cx + 182, gy - 110), "pierced floor", 18, SOFT, anchor="lm")
        label(d, (cx + 182, gy - 170), "chamber", 18, SOFT, anchor="lm")
        label(d, (cx + 30, gy - 316), "flue", 18, SOFT, anchor="lm")
        label(d, (cx, gy + 30), "fireclay bricks, joints daubed shut", 18, SOFT)
        # lime: limestone -> quicklime -> putty -> mortar, plaster, limewash
        x0 = 640
        steps = [(x0, "limestone", LIME), (x0 + 170, "quicklime", (246, 244, 236)), (x0 + 340, "lime putty", PALE)]
        for i, (x, t, col) in enumerate(steps):
            d.ellipse([x, 130, x + 110, 190], fill=col, outline=INK, width=3)
            label(d, (x + 55, 214), t, 19, bold=True)
            if i < 2:
                arrow(d, (x + 116, 160), (x + 164, 160), RED if i == 0 else (90, 120, 150), 5, 14)
        label(d, (x0 + 140, 116), "strong fire", 15, RED)
        label(d, (x0 + 310, 116), "water", 15, (90, 120, 150))
        uses = [("+ sand", "lime mortar", "lays bricks"), ("+ sand, grass", "lime plaster", "on walls"),
                ("+ more water", "limewash", "dries white")]
        arrow(d, (x0 + 395, 228), (x0 + 395, 250), SOFT, 3, 10)
        for i, (a, b, c) in enumerate(uses):
            y = 270 + i * 50
            label(d, (x0 + 230, y), a, 17, SOFT, anchor="rm")
            label(d, (x0 + 250, y), b, 19, anchor="lm", bold=True)
            label(d, (x0 + 410, y), c, 17, SOFT, anchor="lm")
        caption(d, 880, "Lime", "a clean limewashed room keeps food", "longer; lime water dehairs hides")
        return im

    # --- rope ladder, bridge and hoist ---------------------------------------------------
    def rope_works():
        im, d = g.paper(124)
        label(d, (W // 2, 40), "Rope ladders, bridges and hoists", 34, bold=True)
        gy = 380
        # 1. ladder pegged at a cliff edge, hanging down the face
        cx = 200
        d.polygon([(40, 160), (190, 160), (190, gy), (40, gy)], fill=STONE, outline=INK)
        d.rectangle([40, 150, 190, 160], fill=GRASS, outline=INK)
        d.line([(190, gy), (370, gy)], fill=INK, width=3)
        d.polygon([(150, 150), (160, 172), (170, 150)], fill=WOOD, outline=INK)
        for x in (196, 226):
            d.line([(160, 156), (x, 166), (x, gy - 6)], fill=ROPE, width=4)
        for y in range(186, gy - 10, 26):
            d.line([(196, y), (226, y)], fill=WOOD, width=5)
        d.ellipse([234, 230, 262, 258], fill=(200, 170, 140), outline=INK, width=2)
        d.line([(248, 258), (248, 320)], fill=INK, width=6)
        d.line([(248, 270), (226, 262)], fill=INK, width=5)
        d.line([(248, 320), (228, 340)], fill=INK, width=5)
        label(d, (150, 136), "peg", 16, SOFT)
        caption(d, cx, "1. Rope ladder", "peg it at the edge, let it down;", "W up, S down, Space lets go")
        # 2. bridge between two pairs of posts across a gap
        cx = 600
        d.polygon([(400, 240), (470, 240), (470, gy), (400, gy)], fill=DIRT, outline=INK)
        d.polygon([(730, 240), (800, 240), (800, gy), (730, gy)], fill=DIRT, outline=INK)
        for x in (455, 745):
            stick(d, (x, 240), (x, 180), 8)
        sag = [(470 + t * 260, 244 + 30 * math.sin(math.pi * t)) for t in [i / 20 for i in range(21)]]
        hand = [(455 + t * 290, 186 + 26 * math.sin(math.pi * t)) for t in [i / 20 for i in range(21)]]
        d.line(hand, fill=ROPE, width=3)
        for i, (x, y) in enumerate(sag[:-1]):
            d.rectangle([x, y - 4, x + 12, y + 4], fill=WOOD, outline=INK)
            if i % 2 == 0:
                hx, hy = hand[i]
                d.line([(hx, hy), (x + 6, y)], fill=ROPE, width=1)
        d.line(sag, fill=ROPE, width=3)
        label(d, (cx, 300), "a gap", 18, SOFT)
        caption(d, cx, "2. Rope bridge", "two posts or trees each end;", "planks or poles lashed on")
        # 3. hoist: pulley under a beam, block and tackle; and a pole tripod
        cx = 990
        d.line([(830, gy), (1160, gy)], fill=INK, width=3)
        d.rectangle([840, 150, 990, 170], fill=WOOD, outline=INK, width=3)
        for x, n in ((880, 1), (950, 2)):
            for k in range(n):
                py = 190 + k * 70
                d.ellipse([x - 14, py - 14, x + 14, py + 14], fill=WOOD, outline=INK, width=3)
                d.ellipse([x - 4, py - 4, x + 4, py + 4], fill=INK)
            d.line([(x, 170), (x, 176)], fill=INK, width=3)
            bottom = 300 if n == 1 else 330
            d.line([(x - 14, 190), (x - 14, bottom)], fill=ROPE, width=3)
            d.line([(x + 14, 190), (x + 14, bottom - 40)], fill=ROPE, width=3)
            d.rectangle([x - 26, bottom, x + 22, bottom + 34], fill=(150, 120, 80), outline=INK, width=2)
        label(d, (880, 136), "one", 16, SOFT)
        label(d, (950, 136), "two", 16, SOFT)
        # tripod
        tx = 1090
        for lx in (1030, 1090, 1150):
            stick(d, (tx, 170), (lx, gy), 5)
        d.ellipse([tx - 12, 186, tx + 12, 210], fill=WOOD, outline=INK, width=2)
        d.line([(tx, 210), (tx, 320)], fill=ROPE, width=3)
        d.polygon([(tx - 6, 320), (tx + 6, 320), (tx, 334)], fill=INK)
        caption(d, cx, "3. Hoists", "two pulleys lift twice the load;", "a tripod of poles stands anywhere")
        return im

    # --- bees: smoke, open, take, leave one ---------------------------------------------
    def bees():
        im, d = g.paper(125)
        label(d, (W // 2, 40), "Bees and honey", 34, bold=True)
        gy = 380

        def oak(cx, opened, combs):
            d.rectangle([cx - 46, 120, cx + 46, gy], fill=BARK, outline=INK, width=3)
            for y in range(140, gy, 30):
                d.line([(cx - 40, y), (cx - 20, y + 12)], fill=(90, 68, 48), width=2)
            if opened:
                d.ellipse([cx - 30, 190, cx + 30, 330], fill=(58, 44, 34), outline=INK, width=3)
                for k in range(combs):
                    x = cx - 18 + k * 14
                    d.rounded_rectangle([x - 5, 202, x + 5, 316], 5, fill=HONEY, outline=INK)
            else:
                d.ellipse([cx - 8, 250, cx + 8, 296], fill=(40, 30, 24))
            d.line([(cx - 60, gy), (cx + 60, gy)], fill=INK, width=3)

        def bee(x, y):
            d.ellipse([x - 5, y - 3, x + 5, y + 3], fill=(176, 132, 52), outline=INK)
            d.line([(x - 2, y - 3), (x - 6, y - 8)], fill=SOFT, width=1)
            d.line([(x + 2, y - 3), (x + 6, y - 8)], fill=SOFT, width=1)

        # 1. smoke them calm
        cx = 170
        oak(cx, False, 0)
        for x, y in ((cx + 22, 258), (cx + 40, 236), (cx + 30, 290)):
            bee(x, y)
        d.rounded_rectangle([cx + 70, 284, cx + 100, 300], 5, fill=(150, 110, 70), outline=INK)
        for k in range(4):
            r = 10 + k * 6
            d.arc([cx + 60 - k * 12, 250 - k * 26, cx + 60 - k * 12 + r * 2, 250 - k * 26 + r * 2], 120, 330, fill=(150, 140, 130), width=3)
        caption(d, cx, "1. Smoke them calm", "smouldering amadou,", "or a grass smudge nearby")
        arrow(d, (290, 250), (330, 250), INK, 4, 12)
        # 2. open the hollow with an axe; combs show
        cx = 450
        oak(cx, True, 4)
        stick(d, (cx + 60, 170), (cx + 120, 110), 6)
        d.polygon([(cx + 50, 160), (cx + 74, 150), (cx + 70, 186)], fill=STONE, outline=INK)
        caption(d, cx, "2. Cut it open", "an axe or adze; each slab", "is one comb (E takes it)")
        arrow(d, (570, 250), (610, 250), INK, 4, 12)
        # 3. leave one comb and they stay
        cx = 730
        oak(cx, True, 1)
        bee(cx + 10, 180)
        bee(cx - 20, 170)
        caption(d, cx, "3. Leave one comb", "the last comb, or the brood,", "drives the colony out")
        # kept hive near the bee tree
        cx = 1010
        d.line([(880, gy), (1160, gy)], fill=INK, width=3)
        d.rounded_rectangle([cx - 50, gy - 140, cx + 50, gy], 20, fill=WOOD, outline=INK, width=3)
        d.rectangle([cx - 60, gy - 156, cx + 60, gy - 136], fill=BARK, outline=INK, width=3)
        d.ellipse([cx - 8, gy - 40, cx + 8, gy - 24], fill=(40, 30, 24))
        for x, y in ((cx - 70, 200), (cx - 40, 180), (cx - 90, 230), (cx + 30, 190), (cx + 70, 210)):
            bee(x, y)
        caption(d, cx, "A kept hive", "set near a bee tree, a swarm", "moves in; beeswax helps")
        return im

    # --- berry juice: mash, strain, ferment --------------------------------------------
    def juicing():
        im, d = g.paper(126)
        label(d, (W // 2, 40), "Berry juice and berry wine", 34, bold=True)
        gy = 380
        # 1. mash in the mortar
        cx = 180
        d.line([(60, gy), (300, gy)], fill=INK, width=3)
        d.rounded_rectangle([cx - 95, gy - 90, cx + 95, gy], 18, fill=STONE, outline=INK, width=3)
        d.chord([cx - 66, gy - 140, cx + 66, gy - 30], 0, 180, fill=BERRY, outline=INK, width=3)
        d.line([(cx - 66, gy - 85), (cx + 66, gy - 85)], fill=STONE, width=6)
        d.ellipse([cx - 66, gy - 96, cx + 66, gy - 76], fill=BERRY, outline=INK, width=2)
        for k in range(6):
            x = cx - 46 + k * 18
            d.ellipse([x - 7, gy - 98 - (k % 2) * 6, x + 7, gy - 84 - (k % 2) * 6], fill=(180, 50, 74), outline=INK)
        pebble(d, cx + 30, gy - 190, 26)
        arrow(d, (cx + 30, gy - 160), (cx + 30, gy - 112), RED, 4, 12)
        caption(d, cx, "1. Mash", "berries in a mortar,", "pounded with a hammerstone")
        arrow(d, (310, 280), (360, 280), INK, 4, 12)
        # 2. strain through a cloth into a tub
        cx = 490
        d.line([(370, gy), (610, gy)], fill=INK, width=3)
        tub(d, cx, gy, 130, 70, BERRY)
        d.polygon([(cx - 70, 190), (cx + 70, 190), (cx + 20, 270), (cx - 20, 270)], fill=CLOTH, outline=INK)
        d.ellipse([cx - 40, 196, cx + 40, 230], fill=BERRY, outline=INK, width=2)
        for y in (282, 300):
            d.ellipse([cx - 4, y, cx + 4, y + 10], fill=BERRY)
        label(d, (cx - 110, 200), "cloth", 16, SOFT, anchor="rm")
        label(d, (cx - 110, 222), "or basket", 16, SOFT, anchor="rm")
        caption(d, cx, "2. Strain", "juice runs into the tub;", "the pulp stays in your hands")
        arrow(d, (620, 280), (670, 280), INK, 4, 12)
        # 3. wait: juice ferments into wine; closed keeps it, open sours
        cx = 800
        d.line([(690, gy), (910, gy)], fill=INK, width=3)
        pot(d, cx, gy, 110, 150, CLAY)
        d.rectangle([cx - 46, gy - 158, cx + 46, gy - 146], fill=WOOD, outline=INK, width=2)
        d.ellipse([cx - 32, gy - 100, cx + 32, gy - 40], fill=(120, 30, 52), outline=INK, width=2)
        label(d, (cx, gy - 70), "wine", 15, PAPER)
        caption(d, cx, "3. Let it stand", "in a jar that doesn't leak,", "juice turns to berry wine")
        # what keeps and what sours
        cx = 1050
        d.line([(940, gy), (1160, gy)], fill=INK, width=3)
        pot(d, 1000, gy, 60, 90, CLAY)
        d.rectangle([980, gy - 96, 1020, gy - 88], fill=WOOD, outline=INK)
        pot(d, 1100, gy, 60, 90, CLAY)
        label(d, (1000, gy - 136), "with a lid:", 16, GREEN)
        label(d, (1000, gy - 114), "keeps", 16, GREEN)
        label(d, (1100, gy - 136), "left open:", 16, RED)
        label(d, (1100, gy - 114), "vinegar", 16, RED)
        caption(d, cx, "Keep it closed", "a lid or a stoppered skin;", "boil elderberry juice first")
        return im

    return {"finding": finding, "first_shelters": first_shelters, "kiln": kiln,
            "rope_works": rope_works, "bees": bees, "juicing": juicing}
