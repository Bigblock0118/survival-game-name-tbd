"""Field guide diagrams (preview v8): the knapping stones (Block, 2026-12-20:
more stones knappable beyond chert), each drawn as a struck lump with where it
is found and how it knaps, in the same ink-on-parchment style as guide_art.py,
which passes itself in as `g`.
No numbers with units: the guide text carries those through Units."""
import math
import random


def pictures(g):
    W = g.W
    INK, SOFT, RED = g.INK, g.SOFT, g.RED
    label = g.label

    # name, fill, light, dark, where found, how it knaps, heat-treats
    STONES = [
        ("Chert", (150, 128, 122), (190, 170, 162), (104, 88, 84), "limestone hills, banks", "good all round", True),
        ("Flint", (88, 84, 92), (140, 136, 146), (52, 50, 58), "limestone, banks, caves", "the finest edge", True),
        ("Quartzite", (196, 174, 152), (226, 210, 192), (150, 128, 108), "sandstone, banks", "tough, a rougher edge", True),
        ("Vein quartz", (214, 212, 204), (240, 238, 232), (166, 162, 152), "granite, banks", "hard to work", False),
        ("Basalt", (84, 84, 90), (124, 124, 130), (54, 54, 60), "volcanic fields", "tough, a dull edge", False),
        ("Obsidian", (40, 36, 48), (104, 100, 124), (22, 20, 28), "round a volcanic vent", "sharpest, but brittle", False),
    ]

    def lump(d, cx, cy, r, fill, light, dark, seed):
        rnd = random.Random(seed)
        pts = []
        n = 9
        for k in range(n):
            a = k / n * math.tau + rnd.uniform(-0.15, 0.15)
            rr = r * rnd.uniform(0.78, 1.05)
            pts.append((cx + math.cos(a) * rr * 1.25, cy + math.sin(a) * rr * 0.8))
        d.polygon(pts, fill=fill, outline=INK, width=3)
        # Flake scars: facets struck off, light on the upper side.
        for k in range(4):
            a = rnd.uniform(math.pi * 1.05, math.pi * 1.95)
            fx = cx + math.cos(a) * r * 0.55
            fy = cy + math.sin(a) * r * 0.4
            w = r * rnd.uniform(0.28, 0.4)
            d.polygon([(fx - w, fy + w * 0.2), (fx, fy - w * 0.6), (fx + w, fy + w * 0.1), (fx + w * 0.2, fy + w * 0.5)],
                      fill=light if k % 2 == 0 else fill, outline=dark, width=2)
        # Ripples of a conchoidal break.
        for k in range(3):
            rr = r * (0.25 + k * 0.14)
            d.arc([cx - rr + r * 0.25, cy - rr * 0.6 + r * 0.2, cx + rr + r * 0.25, cy + rr * 0.6 + r * 0.2], 200, 330, fill=dark, width=2)

    def flame(d, x, y):
        d.polygon([(x, y - 16), (x + 9, y + 2), (x + 4, y + 10), (x - 4, y + 10), (x - 9, y + 2)], fill=RED, outline=INK)
        d.polygon([(x, y - 4), (x + 4, y + 5), (x - 4, y + 5)], fill=(226, 180, 90))

    def knapping_stones():
        im, d = g.paper(81)
        label(d, (W // 2, 40), "Stones that knap", 34, bold=True)
        cols = 3
        cw = (W - 80) // cols
        for i, (name, fill, light, dark, where, how, heat) in enumerate(STONES):
            cx = 40 + cw * (i % cols) + cw // 2
            cy = 150 + (i // cols) * 210
            lump(d, cx - 100, cy, 44, fill, light, dark, 90 + i)
            label(d, (cx - 30, cy - 34), name, 24, INK, anchor="lm", bold=True)
            label(d, (cx - 30, cy - 2), how, 18, INK, anchor="lm")
            label(d, (cx - 30, cy + 26), where, 17, SOFT, anchor="lm")
            if heat:
                flame(d, cx - 158, cy - 40)
        flame(d, 360, 488)
        label(d, (380, 490), "gets better buried under a fire", 18, SOFT, anchor="lm")
        return im

    return {"knapping_stones": knapping_stones}
