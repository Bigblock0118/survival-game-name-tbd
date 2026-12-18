"""Field guide diagrams (preview v5): cold-hammering native copper, and
smelting and casting copper (2026-12-18), in the same ink-on-parchment style
as guide_art.py, which passes itself in as `g`.
No numbers with units: the guide text carries those through Units."""


def pictures(g):
    W, H = g.W, g.H
    INK, SOFT, RED, GREEN = g.INK, g.SOFT, g.RED, g.GREEN
    WOOD, BARK, STONE = g.WOOD, g.BARK, g.STONE
    label, arrow = g.label, g.arrow
    CU = (196, 118, 70)
    CU_D = (150, 86, 52)
    ROCK = (160, 154, 144)
    COAL = (58, 52, 48)
    SAND = (196, 170, 128)
    SAND_D = (120, 96, 66)
    FIRE = [(200, 80, 30), (230, 140, 40), (240, 200, 90)]
    GLOW = [((60, 54, 50), "cool"), ((150, 50, 30), "dull red"), ((205, 60, 35), "cherry red"),
            ((240, 140, 40), "bright orange"), ((252, 236, 170), "yellow-white")]

    def caption(d, cx, title, sub="", sub2=""):
        label(d, (cx, 432), title, 25, bold=True)
        if sub:
            label(d, (cx, 464), sub, 18, SOFT)
        if sub2:
            label(d, (cx, 490), sub2, 18, SOFT)

    def flames(d, cx, gy, w=60):
        for k, c in enumerate(FIRE):
            ww = w - k * 16
            d.polygon([(cx - ww, gy), (cx - ww * 0.4, gy - 70 + k * 12), (cx, gy - 100 + k * 22),
                       (cx + ww * 0.5, gy - 66 + k * 12), (cx + ww, gy)], fill=c)

    def hammer(d, x, y):
        d.rounded_rectangle([x - 34, y - 22, x + 34, y + 22], 16, fill=ROCK, outline=INK, width=3)

    def anvil(d, cx, gy):
        d.rounded_rectangle([cx - 90, gy - 46, cx + 90, gy], 10, fill=STONE, outline=INK, width=3)

    def cold_hammering():
        im, d = g.paper(51)
        label(d, (W // 2, 40), "Hammering native copper cold", 34, bold=True)
        gy = 380
        # 1. hammer the nugget on a stone
        cx = 200
        anvil(d, cx, gy)
        d.rectangle([cx - 40, gy - 58, cx + 40, gy - 46], fill=CU, outline=INK, width=2)
        hammer(d, cx + 10, 200)
        arrow(d, (cx + 10, 228), (cx + 10, gy - 66), INK, 4, 14)
        caption(d, cx, "1. Hammer it out on a stone", "with a hammerstone: each blow", "makes the copper harder")
        # 2. anneal in the fire
        cx = 600
        d.line([(cx - 150, gy), (cx + 150, gy)], fill=INK, width=3)
        flames(d, cx, gy)
        d.rectangle([cx - 30, gy - 40, cx + 30, gy - 30], fill=(205, 60, 35), outline=INK, width=2)
        label(d, (cx, 150), "dull red, then quench", 20, RED, bold=True)
        caption(d, cx, "2. Anneal it in a fire", "heat it to a dull red glow:", "it is soft to work again")
        # 3. too long cold: it cracks
        cx = 1000
        anvil(d, cx, gy)
        d.polygon([(cx - 60, gy - 58), (cx + 60, gy - 58), (cx + 50, gy - 46), (cx - 50, gy - 46)], fill=CU, outline=INK, width=2)
        for k in range(4):
            x = cx - 40 + k * 26
            d.line([(x, gy - 58), (x + 6, gy - 52), (x - 2, gy - 46)], fill=INK, width=2)
        label(d, (cx, 230), "hard: good", 20, GREEN, bold=True)
        label(d, (cx, 258), "over-hammered: brittle", 20, RED, bold=True)
        caption(d, cx, "3. Don't overwork it", "too many blows without annealing", "and the copper turns brittle")
        return im

    def smelting():
        im, d = g.paper(53)
        label(d, (W // 2, 40), "Melting copper in a crucible and casting it", 32, bold=True)
        gy = 380
        # 1. the crucible deep in a charcoal fire
        cx = 200
        d.line([(cx - 160, gy), (cx + 160, gy)], fill=INK, width=3)
        for k in range(26):
            x = cx - 120 + (k * 37) % 240
            y = gy - 14 - (k * 23) % 60
            d.rectangle([x, y, x + 18, y + 12], fill=COAL if k % 3 else (230, 120, 40), outline=INK)
        d.polygon([(cx - 34, gy - 120), (cx + 34, gy - 120), (cx + 24, gy - 40), (cx - 24, gy - 40)], fill=(184, 170, 150), outline=INK, width=3)
        d.rectangle([cx - 28, gy - 118, cx + 28, gy - 104], fill=(140, 150, 110), outline=INK, width=1)
        caption(d, cx, "1. A crucible in charcoal", "charged with malachite or", "native copper; wood isn't hot enough")
        # 2. the glow: read the heat; bellows speed it
        x0 = 420
        for i, (c, nm) in enumerate(GLOW):
            y = 110 + i * 46
            d.rectangle([x0, y, x0 + 70, y + 34], fill=c, outline=INK, width=2)
            label(d, (x0 + 86, y + 17), nm, 20, INK, anchor="lm")
        label(d, (x0 + 140, 345), "molten at yellow-white", 20, RED, bold=True)
        d.polygon([(x0 + 250, 170), (x0 + 330, 150), (x0 + 330, 250), (x0 + 250, 230)], fill=(140, 100, 66), outline=INK, width=3)
        d.line([(x0 + 330, 200), (x0 + 380, 200)], fill=WOOD, width=10)
        arrow(d, (x0 + 340, 260), (x0 + 380, 300), SOFT, 3, 12)
        label(d, (x0 + 290, 120), "bellows: faster", 18, SOFT)
        caption(d, x0 + 160, "2. Watch the glow", "it melts slowly on charcoal alone;", "bellows make it far quicker")
        # 3. pour into a mould
        cx = 1000
        d.rectangle([cx - 130, gy - 50, cx + 130, gy], fill=SAND, outline=INK, width=3)
        d.polygon([(cx - 40, gy - 50), (cx + 40, gy - 50), (cx + 60, gy - 44), (cx - 60, gy - 44)], fill=SAND_D)
        d.polygon([(cx - 20, gy - 50), (cx + 20, gy - 50), (cx + 40, gy - 44), (cx - 40, gy - 44)], fill=(252, 220, 140))
        d.polygon([(cx - 110, 170), (cx - 50, 150), (cx - 30, 210), (cx - 90, 230)], fill=(184, 170, 150), outline=INK, width=3)
        d.line([(cx - 40, 200), (cx - 10, gy - 52)], fill=(252, 200, 110), width=8)
        d.line([(cx - 160, 120), (cx - 90, 190)], fill=WOOD, width=6)
        label(d, (cx + 80, 200), "carved stone,", 18, SOFT)
        label(d, (cx + 80, 222), "or fired clay", 18, SOFT)
        caption(d, cx, "3. Pour it into a mould", "then hammer the edge hard", "and grind it before hafting")
        return im

    FCLAY = (214, 180, 140)

    def coals(d, cx, gy, w, h, n=20, seed=0):
        for k in range(n):
            x = cx - w // 2 + (k * 37 + seed) % (w - 18)
            y = gy - 14 - (k * 23 + seed) % h
            d.rectangle([x, y, x + 16, y + 11], fill=COAL if k % 3 else (230, 120, 40), outline=INK)

    def bellows(d, x, y):
        d.polygon([(x - 80, y - 30), (x, y - 14), (x, y + 14), (x - 80, y + 30)], fill=(140, 100, 66), outline=INK, width=3)
        d.line([(x, y), (x + 40, y)], fill=WOOD, width=9)

    def furnaces():
        im, d = g.paper(55)
        label(d, (W // 2, 40), "Furnaces: the bowl furnace, then the shaft", 32, bold=True)
        gy = 380
        # 1. the bowl furnace: a fireclay lining in the pit, a tuyere for the bellows
        cx = 330
        d.line([(cx - 230, gy), (cx + 230, gy)], fill=INK, width=3)
        d.polygon([(cx - 130, gy - 110), (cx - 100, gy - 110), (cx - 90, gy - 20), (cx + 90, gy - 20), (cx + 100, gy - 110), (cx + 130, gy - 110),
                   (cx + 120, gy + 6), (cx - 120, gy + 6)], fill=FCLAY, outline=INK, width=3)
        coals(d, cx, gy - 18, 170, 70, 18)
        d.polygon([(cx - 30, gy - 140), (cx + 30, gy - 140), (cx + 22, gy - 70), (cx - 22, gy - 70)], fill=(184, 170, 150), outline=INK, width=3)
        d.rectangle([cx + 100, gy - 66, cx + 170, gy - 48], fill=FCLAY, outline=INK, width=2)
        bellows(d, cx + 250, gy - 57)
        label(d, (cx - 150, 245), "fireclay lining", 18, SOFT)
        label(d, (cx + 200, 270), "tuyere", 18, SOFT)
        label(d, (cx, 220), "crucible", 18, SOFT)
        caption(d, cx, "1. A bowl furnace", "the lining holds the heat: hotter, sooner,", "on less charcoal; the tuyere takes the bellows")
        # 2. the shaft furnace: ore and charcoal straight in, cakes at the bottom
        cx = 880
        d.line([(cx - 200, gy), (cx + 200, gy)], fill=INK, width=3)
        d.rectangle([cx - 90, 100, cx - 60, gy], fill=FCLAY, outline=INK, width=3)
        d.rectangle([cx + 60, 100, cx + 90, gy - 70], fill=FCLAY, outline=INK, width=3)
        d.rectangle([cx + 60, gy - 40, cx + 90, gy], fill=FCLAY, outline=INK, width=3)
        for k in range(7):
            y = 130 + k * 30
            d.rectangle([cx - 56, y, cx + 56, y + 13], fill=COAL, outline=INK)
            d.rectangle([cx - 40 + (k % 3) * 20, y + 14, cx - 10 + (k % 3) * 20, y + 26], fill=(110, 150, 110), outline=INK)
        d.ellipse([cx - 50, gy - 30, cx + 50, gy - 4], fill=CU, outline=INK, width=2)
        d.rectangle([cx + 90, gy - 66, cx + 140, gy - 46], fill=FCLAY, outline=INK, width=2)
        bellows(d, cx + 220, gy - 56)
        arrow(d, (cx - 150, 110), (cx - 70, 150), SOFT, 3, 12)
        label(d, (cx - 170, 92), "ore and charcoal", 18, SOFT)
        label(d, (cx - 150, gy - 18), "copper cake", 18, SOFT)
        caption(d, cx, "2. A shaft on top", "ore goes straight in; with the bellows", "copper runs down into cakes")
        return im

    return {"cold_hammering": cold_hammering, "smelting": smelting, "furnaces": furnaces}
