"""Field guide diagram (preview v14): the marks on an inventory slot (Block's
slot list, 2026-12-28). Same ink-on-parchment style as guide_art.py, which
passes itself in as `g`; the mark colours are scripts/ui/slot_marks.gd's.
No numbers with units: the guide text carries those through Units."""


def pictures(g):
    W = g.W
    INK, SOFT, WOOD, BARK = g.INK, g.SOFT, g.WOOD, g.BARK
    label = g.label
    SLOT = (66, 56, 44)
    CLAY = (168, 112, 82)
    DAMP = (138, 138, 132)
    FIRECLAY = (206, 190, 158)
    DROP = (115, 224, 82)
    CRUMB = (204, 168, 118)
    WAIT = (140, 184, 217)
    WATER = (82, 163, 255)
    UNSAFE = (128, 138, 51)
    AMBER = (242, 168, 41)
    COPPER = (219, 122, 66)
    PALE = (242, 237, 219)
    S = 148

    def stick(d, x, y):
        d.line([(x + 30, y + 52), (x + 112, y + 98)], fill=BARK, width=17)
        d.line([(x + 33, y + 51), (x + 109, y + 93)], fill=WOOD, width=8)
        d.line([(x + 70, y + 72), (x + 84, y + 58)], fill=BARK, width=8)

    def pot(d, x, y, col):
        d.polygon([(x + 38, y + 58), (x + 98, y + 58), (x + 110, y + 76), (x + 96, y + 112), (x + 40, y + 112),
                   (x + 26, y + 76)], fill=col, outline=INK)
        d.ellipse([x + 40, y + 44, x + 96, y + 68], fill=col, outline=INK, width=3)

    def bar(d, x, y, share, col, lid=False):
        d.rectangle([x + S - 26, y + 34, x + S - 13, y + S - 12], fill=(30, 24, 18))
        h = int((S - 50) * share)
        d.rectangle([x + S - 24, y + S - 14 - h, x + S - 15, y + S - 14], fill=col)
        if lid:
            d.rectangle([x + S - 33, y + 22, x + S - 6, y + 31], fill=PALE, outline=(30, 24, 18), width=2)

    def droplet(d, x, y):
        cx, cy = x + 28, y + S - 30
        d.polygon([(cx, cy - 22), (cx + 11, cy - 2), (cx - 11, cy - 2)], fill=DROP)
        d.ellipse([cx - 12, cy - 9, cx + 12, cy + 15], fill=DROP)

    def crumbs(d, x, y):
        cx, cy = x + 30, y + S - 28
        for px, py in ((-10, -8), (5, -13), (10, 3), (-5, 8), (-13, 5), (3, -3)):
            d.rectangle([cx + px - 4, cy + py - 4, cx + px + 4, cy + py + 4], fill=CRUMB, outline=INK)

    def slot_marks():
        im, d = g.paper(47)
        label(d, (W // 2, 38), "Reading your slots", 34, bold=True)
        cells = [
            ("Wet wood", "will not light", lambda x, y: (stick(d, x, y), droplet(d, x, y))),
            ("Dry wood", "no mark", lambda x, y: stick(d, x, y)),
            ("Rotting wood", "brown crumbs", lambda x, y: (stick(d, x, y), crumbs(d, x, y))),
            ("Damp clay or a soak", "the bar drains as it goes", lambda x, y: (pot(d, x, y, DAMP), bar(d, x, y, 0.6, WAIT))),
            ("Clean water", "how full it is", lambda x, y: (pot(d, x, y, CLAY), bar(d, x, y, 0.95, WATER))),
            ("Unsafe water", "boil it first", lambda x, y: (pot(d, x, y, CLAY), bar(d, x, y, 0.55, UNSAFE))),
            ("Honey or mead", "a cap means lidded", lambda x, y: (pot(d, x, y, CLAY), bar(d, x, y, 0.65, AMBER, True))),
            ("Metal in a crucible", "copper or bronze", lambda x, y: (pot(d, x, y, FIRECLAY), bar(d, x, y, 0.6, COPPER))),
        ]
        for i, (title, sub, draw) in enumerate(cells):
            x = 76 + (i % 4) * 300
            y = 72 + (i // 4) * 226
            d.rounded_rectangle([x, y, x + S, y + S], 12, fill=SLOT, outline=INK, width=4)
            draw(x, y)
            label(d, (x + S // 2, y + S + 22), title, 21, bold=True)
            label(d, (x + S // 2, y + S + 48), sub, 17, SOFT)
        return im

    return {"slot_marks": slot_marks}
