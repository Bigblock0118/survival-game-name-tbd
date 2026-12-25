"""Field guide diagrams (preview v13): pictures for six wordy pages that had
none, drawn for Block's readability pass (2026-12-25: "pictures and diagrams
are ideal, less massive blocks of text"): weather, snow and ice, fishing,
keeping a fire, a mill's power carried to machines, and storage.
Same ink-on-parchment style as guide_art.py, which passes itself in as `g`.
No numbers with units: the guide text carries those through Units."""
import math


def pictures(g):
    W = g.W
    INK, SOFT, RED, GREEN, GOLD = g.INK, g.SOFT, g.RED, g.GREEN, g.GOLD
    DIRT, WOOD, BARK, PAPER, STONE, SKY = g.DIRT, g.WOOD, g.BARK, g.PAPER, g.STONE, g.SKY
    label, arrow, step_num = g.label, g.arrow, g.step_num
    GRASS = (112, 124, 74)
    LEAF = (96, 118, 64)
    WATER = (120, 150, 164)
    DEEP = (92, 122, 140)
    ICE = (206, 222, 228)
    SNOW = (238, 238, 232)
    CLOUD = (176, 178, 172)
    DARK = (120, 122, 124)
    FIRE = (214, 120, 48)
    FLAME = (236, 186, 76)
    EMBER = (178, 64, 34)
    ASH = (168, 164, 156)
    ROPE = (178, 150, 100)
    WITHY = (156, 132, 84)
    CLAY = (168, 130, 96)

    def caption(d, cx, title, sub="", sub2="", y=430):
        label(d, (cx, y), title, 23, bold=True)
        if sub:
            label(d, (cx, y + 30), sub, 17, SOFT)
        if sub2:
            label(d, (cx, y + 54), sub2, 17, SOFT)

    def stick(d, a, b, w=8, fill=WOOD):
        d.line([a, b], fill=INK, width=w + 4)
        d.line([a, b], fill=fill, width=w)

    def ground(d, x0, x1, gy, top=GRASS):
        d.rectangle([x0, gy, x1, gy + 40], fill=DIRT)
        d.rectangle([x0, gy - 8, x1, gy], fill=top)
        d.line([(x0, gy), (x1, gy)], fill=INK, width=3)

    def cloud(d, cx, cy, s=1.0, fill=CLOUD):
        for dx, dy, r in ((-40, 6, 26), (-12, -10, 34), (22, -2, 30), (48, 8, 22)):
            d.ellipse([cx + (dx - r) * s, cy + (dy - r) * s, cx + (dx + r) * s, cy + (dy + r) * s], fill=fill, outline=INK, width=2)
        d.rectangle([cx - 58 * s, cy + 4 * s, cx + 66 * s, cy + 26 * s], fill=fill)
        d.line([(cx - 60 * s, cy + 26 * s), (cx + 68 * s, cy + 26 * s)], fill=INK, width=2)

    def rain(d, x0, x1, y0, y1, step=14):
        for x in range(int(x0), int(x1), step):
            for y in range(int(y0), int(y1), 26):
                d.line([(x, y), (x - 5, y + 12)], fill=WATER, width=2)

    def leafy(d, x, gy, h=120, r=40):
        d.rectangle([x - 8, gy - h + r, x + 8, gy], fill=WOOD, outline=INK, width=2)
        for dx, dy, rr in ((0, 0, r), (-r * 0.6, r * 0.35, r * 0.7), (r * 0.6, r * 0.35, r * 0.7)):
            cx, cy = x + dx, gy - h + dy
            d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=LEAF, outline=INK, width=2)

    def flames(d, cx, by, w=40, h=52):
        k = h / 52.0
        d.polygon([(cx - w, by), (cx - w * 0.5, by - 34 * k), (cx - w * 0.2, by - 14 * k), (cx, by - 52 * k),
                   (cx + w * 0.25, by - 16 * k), (cx + w * 0.55, by - 38 * k), (cx + w, by)], fill=FIRE, outline=INK)
        d.polygon([(cx - w * 0.5, by), (cx - w * 0.15, by - 22 * k), (cx + w * 0.1, by - 30 * k), (cx + w * 0.4, by)], fill=FLAME)

    def ring(d, cx, by, w=70):
        for k in range(-3, 4):
            x = cx + k * w / 3.4
            d.ellipse([x - 13, by - 14, x + 13, by + 6], fill=STONE, outline=INK, width=2)

    def logs(d, cx, by, n=3, charred=False):
        for k in range(n):
            y = by - 10 - k * 12
            fill = (70, 54, 40) if charred else WOOD
            d.rounded_rectangle([cx - 44 + k * 6, y - 8, cx + 44 - k * 6, y + 6], 6, fill=fill, outline=INK, width=2)

    def basket(d, cx, by, w=70, h=44, fill=WITHY):
        d.polygon([(cx - w / 2, by - h), (cx + w / 2, by - h), (cx + w / 2 - 8, by), (cx - w / 2 + 8, by)], fill=fill, outline=INK)
        for k in range(1, 4):
            y = by - h + k * h / 4
            d.line([(cx - w / 2 + 3, y), (cx + w / 2 - 3, y)], fill=BARK, width=2)

    # --- weather: it comes across the land on the wind ----------------------------------
    def weather():
        im, d = g.paper(131)
        label(d, (W // 2, 36), "Weather comes across the land on the wind", 32, bold=True)
        gy = 330
        prof = [(20, 250), (120, 210), (230, 236), (330, 300), (430, gy), (700, gy), (760, 280), (830, 262), (900, gy), (1180, gy)]
        d.polygon(prof + [(1180, 380), (20, 380)], fill=DIRT)
        d.line(prof, fill=INK, width=3)
        # west: rain on the hills, coming this way
        cloud(d, 150, 110, 1.1, DARK)
        rain(d, 90, 230, 150, 226)
        arrow(d, (290, 112), (460, 112), INK, 6, 22)
        label(d, (395, 86), "wind, mostly from the west-southwest", 17, SOFT)
        # middle: you, under clouds that arrive next
        cloud(d, 560, 140, 0.9)
        d.ellipse([548, gy - 64, 572, gy - 40], fill=CLAY, outline=INK, width=2)
        d.rectangle([550, gy - 40, 570, gy - 4], fill=(150, 120, 90), outline=INK, width=2)
        label(d, (560, 224), "next, here", 17, SOFT)
        # east: the next valley stays dry
        d.ellipse([1020, 80, 1080, 140], fill=FLAME, outline=INK, width=2)
        for a in range(0, 360, 45):
            r1, r2 = 38, 52
            d.line([(1050 + r1 * math.cos(math.radians(a)), 110 + r1 * math.sin(math.radians(a))),
                    (1050 + r2 * math.cos(math.radians(a)), 110 + r2 * math.sin(math.radians(a)))], fill=GOLD, width=3)
        leafy(d, 980, gy, 110, 34)
        leafy(d, 1110, gy, 120, 38)
        # storm inset: count from flash to thunder
        d.rounded_rectangle([634, 170, 914, 250], 10, fill=(214, 202, 174), outline=SOFT, width=2)
        d.polygon([(668, 182), (654, 212), (666, 212), (652, 242), (684, 204), (670, 204), (682, 182)], fill=FLAME, outline=INK)
        label(d, (796, 196), "flash ... count ... boom", 17, INK, bold=True)
        label(d, (796, 224), "fewer counts, closer storm", 16, SOFT)
        zones = [(200, "Rain on the hills to the west"), (560, "is often on its way to you"), (980, "while the next valley stays dry")]
        for cx, t in zones:
            label(d, (cx, 402), t, 18, bold=True)
        label(d, (W // 2, 446), "Hills catch more rain than low ground. Wind chills you in the open; walls keep it off.", 18, SOFT)
        label(d, (W // 2, 476), "Lightning strikes the tallest thing near it: a lone tree, a high roof, a post.", 18, SOFT)
        return im

    # --- snow and ice: which water freezes first ----------------------------------------
    def snow_ice():
        im, d = g.paper(132)
        label(d, (W // 2, 36), "Snow and ice: what freezes first", 32, bold=True)
        # a pond in cross-section
        gy = 200
        d.rectangle([40, gy, 700, gy + 6], fill=SNOW)
        bowl = [(60, gy), (140, gy + 40), (260, gy + 110), (440, gy + 120), (580, gy + 60), (680, gy)]
        d.polygon(bowl, fill=WATER, outline=INK)
        d.polygon([(60, gy), (680, gy), (680, gy - 4), (60, gy - 4)], fill=INK)
        # ice: thick at the shallow edges, thin over the deep middle
        d.polygon([(60, gy), (220, gy), (200, gy + 16), (90, gy + 16)], fill=ICE, outline=INK)
        d.polygon([(520, gy), (680, gy), (660, gy + 14), (540, gy + 14)], fill=ICE, outline=INK)
        d.polygon([(220, gy), (520, gy), (520, gy + 6), (220, gy + 6)], fill=ICE, outline=INK)
        d.rectangle([40, gy - 14, 60, gy], fill=DIRT)
        d.rectangle([680, gy - 14, 700, gy], fill=DIRT)
        label(d, (150, gy - 74), "shallow edges:", 17, INK, bold=True)
        label(d, (150, gy - 52), "freeze first", 17, INK, bold=True)
        arrow(d, (150, gy - 40), (140, gy - 4), INK, 3, 10)
        label(d, (370, gy - 74), "deep middle:", 17, RED, bold=True)
        label(d, (370, gy - 52), "stays open longest", 17, RED, bold=True)
        arrow(d, (370, gy - 40), (370, gy - 4), RED, 3, 10)
        label(d, (590, gy - 74), "shallow edges:", 17, INK, bold=True)
        label(d, (590, gy - 52), "freeze first", 17, INK, bold=True)
        arrow(d, (590, gy - 40), (600, gy - 4), INK, 3, 10)
        label(d, (350, gy + 56), "the water cools first, then", 15, PAPER)
        label(d, (350, gy + 76), "ice thickens night by night", 15, PAPER)
        caption(d, 370, "Ponds and lakes", "one frosty night isn't enough;", "walk out only where it is thick", y=380)
        # a stream: the middle stays open
        cx = 960
        d.rectangle([780, 170, 1140, 330], fill=SNOW, outline=SOFT, width=2)
        d.rectangle([840, 170, 1080, 330], fill=ICE)
        d.polygon([(905, 170), (1015, 170), (1030, 330), (890, 330)], fill=DEEP)
        for y in range(190, 320, 34):
            arrow(d, (950, y), (970, y + 18), PAPER, 3, 9)
        d.line([(840, 170), (840, 330)], fill=INK, width=2)
        d.line([(1080, 170), (1080, 330)], fill=INK, width=2)
        label(d, (cx, 150), "seen from above", 16, SOFT)
        # a hole broken for water
        d.ellipse([850, 280, 882, 300], fill=DEEP, outline=INK, width=2)
        stick(d, (872, 236), (866, 282), 5)
        label(d, (960, 346), "break a hole near the bank to drink", 15, INK)
        caption(d, cx, "Streams and rivers", "running water freezes thinner;", "the middle stays open", y=390)
        label(d, (W // 2, 494), "Snow lies where nothing covers overhead, slows walking, and melts in a thaw or rain.", 17, SOFT)
        return im

    # --- fishing: four ways to take fish ------------------------------------------------
    def fishing():
        im, d = g.paper(133)
        label(d, (W // 2, 36), "Fishing: four ways to take fish", 32, bold=True)
        wy = 220
        d.rectangle([30, wy, 1170, 360], fill=WATER)
        d.line([(30, wy), (1170, wy)], fill=INK, width=3)
        d.rectangle([30, 360, 1170, 380], fill=DIRT)
        d.line([(30, 360), (1170, 360)], fill=INK, width=2)

        def fish(x, y, s=1.0, fill=(150, 140, 110)):
            d.ellipse([x - 22 * s, y - 8 * s, x + 18 * s, y + 8 * s], fill=fill, outline=INK, width=2)
            d.polygon([(x + 16 * s, y), (x + 30 * s, y - 9 * s), (x + 30 * s, y + 9 * s)], fill=fill, outline=INK)
        # 1. basket trap
        cx = 160
        d.polygon([(cx - 60, 300), (cx + 40, 270), (cx + 40, 340), (cx - 60, 320)], fill=(176, 150, 98), outline=INK)
        for x in range(cx - 50, cx + 40, 14):
            d.line([(x, 290 - (x - cx) * 0.25), (x, 330 + (x - cx) * 0.15)], fill=BARK, width=2)
        d.polygon([(cx + 40, 270), (cx + 60, 290), (cx + 60, 320), (cx + 40, 340)], fill=(140, 116, 74), outline=INK)
        fish(cx + 100, 300, 0.9)
        arrow(d, (cx + 84, 300), (cx + 66, 300), INK, 3, 10)
        caption(d, cx, "1. Basket trap", "set on water; chum in it", "draws fish for about a day", y=420)
        # 2. net
        cx = 440
        d.line([(cx - 90, wy + 4), (cx + 90, wy + 4)], fill=ROPE, width=4)
        for k in range(-4, 5):
            d.ellipse([cx + k * 20 - 5, wy - 2, cx + k * 20 + 5, wy + 8], fill=WOOD, outline=INK)
        for x in range(cx - 90, cx + 91, 18):
            d.line([(x, wy + 6), (x, 330)], fill=INK, width=1)
        for y in range(wy + 6, 331, 18):
            d.line([(cx - 90, y), (cx + 90, y)], fill=INK, width=1)
        fish(cx - 30, 290, 0.8)
        fish(cx + 40, 260, 0.8)
        caption(d, cx, "2. Net", "can take several", "fish at once", y=420)
        # 3. baited line from the bank
        cx = 720
        d.rectangle([600, 150, 690, wy], fill=DIRT, outline=INK, width=2)
        d.rectangle([600, 142, 690, 150], fill=GRASS)
        stick(d, (640, 150), (760, 100), 5)
        d.line([(760, 100), (780, 300)], fill=INK, width=1)
        d.arc([770, 292, 790, 312], 0, 200, fill=INK, width=3)
        d.ellipse([776, 304, 790, 316], fill=RED, outline=INK)
        fish(840, 312, 0.9)
        caption(d, cx, "3. Line and bait", "a gorge or hook, with meat,", "fish or fat in your pack", y=420)
        # 4. weir: hurdles in a V leading to a basket (seen from above)
        cx = 1010
        d.rectangle([880, 90, 1150, 210], fill=WATER, outline=INK, width=2)
        for k in range(6):
            t = k / 5.0
            for y0 in (102, 198):
                x = 1128 - t * 128
                y = y0 + (150 - y0) * t * 0.8
                d.rounded_rectangle([x - 9, y - 6, x + 9, y + 6], 3, fill=WITHY, outline=INK)
        d.ellipse([956, 136, 988, 164], fill=(176, 150, 98), outline=INK, width=2)
        for y in (118, 150, 182):
            arrow(d, (1140, y), (1060, y + (150 - y) * 0.6), PAPER, 3, 10)
        label(d, (cx, 74), "seen from above", 16, SOFT)
        caption(d, cx, "4. Weir", "hurdle arms in a V turn", "fish into the trap at the point", y=420)
        return im

    # --- keeping a fire: its life from fuel to ash, and banking ------------------------
    def fire_keeping():
        im, d = g.paper(134)
        label(d, (W // 2, 36), "Keeping a fire: from flames to embers, and banking it", 30, bold=True)
        gy = 320
        xs = [150, 450, 750, 1050]
        for cx in xs:
            d.line([(cx - 120, gy + 8), (cx + 120, gy + 8)], fill=INK, width=3)
        # 1. burning: feed it
        cx = xs[0]
        ring(d, cx, gy)
        logs(d, cx, gy)
        flames(d, cx, gy - 40, 46, 80)
        stick(d, (cx + 70, gy - 150), (cx + 30, gy - 110), 10)
        arrow(d, (cx + 92, gy - 160), (cx + 50, gy - 120), INK, 3, 10)
        caption(d, cx, "1. Burning", "feed it; Shift puts on", "the whole stack at once")
        arrow(d, (cx + 122, 250), (xs[1] - 122, 250), INK, 4, 14)
        # 2. burning low
        cx = xs[1]
        ring(d, cx, gy)
        logs(d, cx, gy, 1, True)
        flames(d, cx, gy - 18, 30, 34)
        caption(d, cx, "2. Burning low", "the logs are gone and", "the light dims; you're told")
        arrow(d, (cx + 122, 250), (xs[2] - 122, 250), INK, 4, 14)
        # 3. embers
        cx = xs[2]
        ring(d, cx, gy)
        for k in range(-3, 4):
            d.ellipse([cx + k * 13 - 9, gy - 22, cx + k * 13 + 9, gy - 8], fill=EMBER, outline=INK)
        caption(d, cx, "3. Embers", "glow a few hours; dry wood", "on them brings it back")
        arrow(d, (cx + 122, 250), (xs[3] - 122, 250), INK, 4, 14)
        # 4. banked under ash with a spade
        cx = xs[3]
        ring(d, cx, gy)
        d.chord([cx - 52, gy - 46, cx + 52, gy + 14], 180, 360, fill=ASH, outline=INK, width=2)
        for k in (-1, 0, 1):
            d.ellipse([cx + k * 16 - 6, gy - 16, cx + k * 16 + 6, gy - 8], fill=EMBER)
        stick(d, (cx + 110, gy - 170), (cx + 60, gy - 70), 7)
        d.polygon([(cx + 46, gy - 76), (cx + 74, gy - 62), (cx + 60, gy - 36), (cx + 34, gy - 50)], fill=WOOD, outline=INK)
        caption(d, cx, "4. Banked", "rake ash over the coals with", "a spade: they keep overnight")
        label(d, (W // 2, 104), "Rain puts out a fire in the open: a roof over it keeps it going.", 19, SOFT)
        return im

    # --- power: a mill's turning carried to machines ------------------------------------
    def power():
        im, d = g.paper(135)
        label(d, (W // 2, 36), "Carrying a mill's power to machines", 32, bold=True)
        sy = 250   # shaft height
        # waterwheel in a stream
        d.rectangle([40, 300, 220, 360], fill=WATER, outline=INK, width=2)
        d.ellipse([60, 170, 200, 310], fill=None, outline=INK, width=4)
        for a in range(0, 360, 30):
            x = 130 + 70 * math.cos(math.radians(a))
            y = 240 + 70 * math.sin(math.radians(a))
            d.line([(130, 240), (x, y)], fill=WOOD, width=4)
            d.rectangle([x - 8, y - 8, x + 8, y + 8], fill=WOOD, outline=INK)
        d.ellipse([120, 230, 140, 250], fill=INK)
        caption(d, 150, "Mill", "grinding takes it all;", "an empty hopper sends it on", y=410)

        def shaft(x0, x1):
            d.rectangle([x0, sy - 7, x1, sy + 7], fill=WOOD, outline=INK, width=2)
            for x in (x0 + 18, x1 - 18):
                d.rectangle([x - 6, sy + 7, x + 6, 330], fill=BARK, outline=INK)
        shaft(140, 380)
        label(d, (270, 140), "shafts: keep runs short", 16, SOFT)
        # gear box turning a corner
        d.rectangle([380, sy - 30, 440, sy + 30], fill=(130, 100, 64), outline=INK, width=3)
        for k in range(8):
            a = math.radians(k * 45)
            d.ellipse([410 + 22 * math.cos(a) - 4, sy + 22 * math.sin(a) - 4, 410 + 22 * math.cos(a) + 4, sy + 22 * math.sin(a) + 4], fill=INK)
        d.rectangle([403, 110, 417, sy - 30], fill=WOOD, outline=INK, width=2)
        caption(d, 410, "Gear box", "turns a corner or splits", "the run in two", y=410)
        # stamp mill up the side shaft
        d.rectangle([380, 70, 440, 110], fill=STONE, outline=INK, width=2)
        label(d, (410, 90), "stamps", 14, INK)
        shaft(440, 600)
        # clutch with lever
        d.rectangle([600, sy - 16, 640, sy + 16], fill=(120, 92, 60), outline=INK, width=2)
        stick(d, (620, sy - 16), (640, sy - 70), 5)
        caption(d, 620, "Clutch", "E throws it in or out to", "stop one machine", y=410)
        shaft(640, 760)
        # belt pulleys with a rope belt across a gap
        for px, py in ((780, sy), (980, 140)):
            d.ellipse([px - 26, py - 26, px + 26, py + 26], fill=WOOD, outline=INK, width=3)
            d.ellipse([px - 6, py - 6, px + 6, py + 6], fill=INK)
        d.line([(780, sy - 26), (980, 140 - 26)], fill=ROPE, width=5)
        d.line([(780, sy + 26), (980, 140 + 26)], fill=ROPE, width=5)
        caption(d, 850, "Rope belt", "ties two pulleys,", "even up a floor", y=410)
        # machine on a floor: saw
        d.rectangle([940, 170, 1160, 186], fill=WOOD, outline=INK, width=2)
        d.rectangle([1010, 90, 1130, 170], fill=(150, 130, 100), outline=INK, width=2)
        for x in range(1016, 1126, 12):
            d.polygon([(x, 170), (x + 6, 178), (x + 12, 170)], fill=STONE, outline=INK)
        label(d, (1070, 128), "saw mill", 15, INK)
        d.rectangle([950, 186, 966, 330], fill=BARK, outline=INK)
        d.rectangle([1134, 186, 1150, 330], fill=BARK, outline=INK)
        caption(d, 1070, "Machines", "share the power;", "too little and one stalls", y=410)
        d.line([(30, 330), (1170, 330)], fill=INK, width=3)
        return im

    # --- storage: where to keep things ---------------------------------------------------
    def storage():
        im, d = g.paper(136)
        label(d, (W // 2, 36), "Storage: where to keep your things", 32, bold=True)
        gy = 330
        ground(d, 30, 1170, gy)
        # 1. lidded bark box
        cx = 150
        d.rectangle([cx - 56, gy - 60, cx + 56, gy], fill=BARK, outline=INK, width=3)
        d.rectangle([cx - 62, gy - 74, cx + 62, gy - 60], fill=(132, 104, 74), outline=INK, width=2)
        for x in (cx - 30, cx, cx + 30):
            d.line([(x, gy - 60), (x, gy)], fill=(92, 70, 50), width=2)
        caption(d, cx, "Bark box", "your first camp store;", "pitch keeps food longer")
        # 2. storage basket and plank box
        cx = 380
        basket(d, cx - 50, gy, 80, 64)
        d.rectangle([cx + 10, gy - 56, cx + 110, gy], fill=WOOD, outline=INK, width=3)
        for y in (gy - 38, gy - 20):
            d.line([(cx + 10, y), (cx + 110, y)], fill=BARK, width=2)
        caption(d, cx, "Basket, plank box", "more slots; a worn", "basket sets down too")
        # 3. raised cache on a tripod
        cx = 620
        stick(d, (cx - 60, gy), (cx, gy - 200), 6)
        stick(d, (cx + 60, gy), (cx, gy - 200), 6)
        stick(d, (cx, gy), (cx, gy - 200), 6)
        d.rectangle([cx - 40, gy - 190, cx + 40, gy - 140], fill=BARK, outline=INK, width=3)
        d.ellipse([cx + 70, gy - 26, cx + 110, gy - 4], fill=(150, 90, 50), outline=INK, width=2)
        d.polygon([(cx + 106, gy - 22), (cx + 124, gy - 34), (cx + 118, gy - 14)], fill=(150, 90, 50), outline=INK)
        label(d, (cx + 92, gy - 46), "can't reach", 14, RED)
        caption(d, cx, "Raised cache", "on a pole tripod, out", "of every animal's reach")
        # 4. storage pit, lined, and the cellar beyond
        cx = 850
        d.rectangle([cx - 60, gy, cx + 60, gy + 40], fill=(92, 70, 50), outline=INK, width=2)
        d.rectangle([cx - 54, gy + 30, cx + 54, gy + 40], fill=(214, 200, 150))
        for k in range(-2, 3):
            d.ellipse([cx + k * 20 - 9, gy + 16, cx + k * 20 + 9, gy + 32], fill=(170, 90, 60), outline=INK)
        label(d, (cx, gy - 20), "lined with bark or grass", 15, SOFT)
        caption(d, cx, "Storage pit", "cool ground keeps", "food; a cellar, longest")
        # 5. clothes and tool racks
        cx = 1082
        stick(d, (cx - 50, gy), (cx - 50, gy - 120), 6)
        stick(d, (cx + 50, gy), (cx + 50, gy - 120), 6)
        stick(d, (cx - 60, gy - 116), (cx + 60, gy - 116), 6)
        d.polygon([(cx - 30, gy - 112), (cx - 10, gy - 112), (cx - 4, gy - 50), (cx - 36, gy - 50)], fill=(196, 180, 140), outline=INK)
        stick(d, (cx + 20, gy - 4), (cx + 30, gy - 110), 4)
        d.polygon([(cx + 26, gy - 110), (cx + 40, gy - 132), (cx + 44, gy - 104)], fill=STONE, outline=INK)
        caption(d, cx, "Racks", "clothes hang on one,", "tools lean on another")
        label(d, (W // 2, 92), "Animals raid food left alone: a raised cache keeps it out of their reach.", 19, SOFT)
        return im

    return {"weather": weather, "snow_ice": snow_ice, "fishing": fishing,
            "fire_keeping": fire_keeping, "power": power, "storage": storage}
