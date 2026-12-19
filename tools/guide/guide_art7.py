"""Field guide diagrams (preview v7): the deadfall, set on its figure-4 and
fallen on a hare (Block, question 803), in the same ink-on-parchment style as
guide_art.py, which passes itself in as `g`.
No numbers with units: the guide text carries those through Units."""
import math


def pictures(g):
    W, H = g.W, g.H
    INK, SOFT, RED, GREEN = g.INK, g.SOFT, g.RED, g.GREEN
    DIRT, WOOD, PAPER = g.DIRT, g.WOOD, g.PAPER
    label, arrow = g.label, g.arrow
    GRASS = (112, 124, 74)
    SLAB = (170, 140, 104)
    FUR = (150, 126, 96)
    BAIT = (96, 130, 60)

    def caption(d, cx, title, sub="", sub2=""):
        label(d, (cx, 430), title, 25, bold=True)
        if sub:
            label(d, (cx, 462), sub, 18, SOFT)
        if sub2:
            label(d, (cx, 488), sub2, 18, SOFT)

    def stick(d, a, b, w=8, fill=WOOD):
        d.line([a, b], fill=INK, width=w + 4)
        d.line([a, b], fill=fill, width=w)

    def ground(d, x0, x1, gy):
        d.rectangle([x0, gy, x1, gy + 40], fill=DIRT)
        d.rectangle([x0, gy - 8, x1, gy], fill=GRASS)
        d.line([(x0, gy), (x1, gy)], fill=INK, width=3)

    def slab(d, a, b, thick=34):
        # A flat stone whose underside runs from a to b, its thickness above.
        dx, dy = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dy)
        nx, ny = dy / ln * thick, -dx / ln * thick
        if ny > 0:
            nx, ny = -nx, -ny
        d.polygon([a, b, (b[0] + nx, b[1] + ny), (a[0] + nx, a[1] + ny)], fill=SLAB, outline=INK, width=3)
        for k in (0.3, 0.55, 0.8):   # a few bedding lines in the stone
            x, y = a[0] + dx * k, a[1] + dy * k
            d.line([(x + nx * 0.3, y + ny * 0.3), (x + nx * 0.7 + dx / ln * 22, y + ny * 0.7 + dy / ln * 22)], fill=SOFT, width=2)

    def hare(d, x, y):
        # A hare lying flat, seen from the side: body, head, two long ears.
        d.ellipse([x - 70, y - 40, x + 40, y], fill=FUR, outline=INK, width=3)
        d.ellipse([x + 22, y - 44, x + 70, y - 8], fill=FUR, outline=INK, width=3)
        for k in range(2):
            d.polygon([(x + 50 + k * 10, y - 38), (x + 74 + k * 16, y - 86), (x + 84 + k * 16, y - 80), (x + 62 + k * 10, y - 34)],
                      fill=FUR, outline=INK)
        d.ellipse([x + 52, y - 32, x + 58, y - 26], fill=INK)

    # --- the deadfall: set on a figure-4, then fallen on a hare -------------------------
    def deadfall():
        im, d = g.paper(71)
        label(d, (W // 2, 40), "A deadfall (side view)", 34, bold=True)
        gy = 360

        # 1. Set: the figure-4 holds the stone up; the bait is on its bait stick.
        cx = 330
        ground(d, 40, 620, gy)
        U = cx + 120
        top = (U, gy - 110)
        catch = (U + 60, gy - 40)
        tip = (U - 50, gy - 168)
        bait_end = (U - 200, gy - 40)
        slab(d, (U - 400, gy), (tip[0] + 26, tip[1] - 14))                       # stone, ground end over the bait
        stick(d, (U, gy), top, 9)                                                  # upright
        stick(d, catch, bait_end, 7)                                               # bait stick, notched to the upright
        stick(d, catch, tip, 8)                                                    # lever across the upright's top
        d.ellipse([bait_end[0] - 16, bait_end[1] - 12, bait_end[0] + 14, bait_end[1] + 12], fill=BAIT, outline=INK, width=2)
        label(d, (U - 14, gy - 70), "upright", 18, SOFT, anchor="rm")
        label(d, (U + 30, gy - 130), "lever", 18, SOFT, anchor="lm")
        label(d, (U - 110, gy - 18), "bait stick", 18, SOFT, anchor="mm")
        label(d, (bait_end[0] - 50, bait_end[1]), "bait", 18, GREEN, anchor="mm")
        label(d, (cx - 40, gy - 250), "a heavy stone (a slab for foxes) or a log", 18, SOFT)
        caption(d, cx, "1. Set", "the stone rests on the lever;", "a tug at the bait drops it")
        arrow(d, (640, gy - 110), (720, gy - 110), INK, 5, 16)

        # 2. Fallen: the stone flat on the hare, the trigger sticks knocked aside.
        cx = 940
        ground(d, 740, W - 40, gy)
        hare(d, cx - 10, gy)
        slab(d, (cx - 190, gy), (cx + 140, gy - 46))
        stick(d, (cx - 230, gy - 6), (cx - 160, gy - 22), 7)
        stick(d, (cx + 150, gy - 8), (cx + 220, gy - 4), 7)
        stick(d, (cx + 170, gy - 30), (cx + 200, gy - 70), 7)
        label(d, (cx, gy - 150), "E: take the catch,", 19, RED)
        label(d, (cx, gy - 124), "E again: prop it up", 19, RED)
        caption(d, cx, "2. Fallen", "it catches nothing more", "until you set it again")
        return im

    return {"deadfall": deadfall}
