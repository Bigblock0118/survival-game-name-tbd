"""Field guide diagram (preview v10): antler working by groove and splinter
(Block, 2026-12-21), in the same ink-on-parchment style as guide_art.py, which
passes itself in as `g`: an antler beam, two grooves cut along it with a
burin, the splinter levered out, and what a blank is carved into.
No numbers with units: the guide text carries those through Units."""
import math

from PIL import ImageDraw  # noqa: F401  (kept for the helpers' type)


def pictures(g):
    W = g.W
    INK, SOFT, RED = g.INK, g.SOFT, g.RED
    label, arrow = g.label, g.arrow
    ANT = (206, 190, 154)
    ANT_L = (228, 216, 186)
    ANT_D = (160, 140, 104)
    CORE = (190, 168, 128)
    CHERT = (178, 150, 140)
    BONE = (232, 224, 202)

    def beam(d, x0, y0, x1, y1, th=22):
        # the beam, a little tapered, with two stubs of tine
        d.polygon([(x0, y0 - th), (x1, y1 - th * 0.7), (x1, y1 + th * 0.7), (x0, y0 + th)], fill=ANT, outline=INK)
        d.rectangle([x0, y0 - th, x0 + 10, y0 + th], fill=ANT_D, outline=INK)
        for tx in (x0 + 70, x0 + 130):
            d.polygon([(tx - 8, y0 - th + 2), (tx + 4, y0 - th - 36), (tx + 14, y0 - th - 32), (tx + 12, y0 - th + 2)], fill=ANT_L, outline=INK)

    def burin(d, cx, cy, s=1.0):
        pts = [(-26, -12), (18, -14), (34, -4), (40, 0), (34, 4), (18, 14), (-26, 12)]
        d.polygon([(cx + x * s, cy + y * s) for x, y in pts], fill=CHERT, outline=INK)
        d.line([(cx - 14 * s, cy - 4 * s), (cx + 22 * s, cy - 2 * s)], fill=(206, 182, 170), width=3)

    def groove_split():
        im, d = g.paper(101)
        label(d, (W // 2, 40), "Groove and splinter: straight blanks from an antler", 32, bold=True)
        xs = [30, 330, 630, 930]
        titles = [("An antler beam", "sawn from the tines"), ("Two grooves", "cut along it with a burin"),
                  ("Lever it out", "the splinter pops free"), ("Blanks", "carved into hooks and points")]
        top, size = 90, 240
        for i, bx in enumerate(xs):
            d.rectangle([bx, top, bx + size, top + size], fill=(232, 222, 196), outline=INK, width=3)
            label(d, (bx + size // 2, top + size + 34), titles[i][0], 25, bold=True)
            label(d, (bx + size // 2, top + size + 64), titles[i][1], 18, SOFT)
            if i < 3:
                arrow(d, (bx + size + 8, top + size // 2), (bx + size + 62, top + size // 2), INK, 5, 14)
        # 1: the beam
        bx = xs[0]
        beam(d, bx + 24, top + 150, bx + size - 20, top + 160)
        # 2: the beam with two grooves and the burin
        bx = xs[1]
        beam(d, bx + 24, top + 150, bx + size - 20, top + 160)
        for off in (-8, 8):
            d.line([(bx + 60, top + 150 + off), (bx + size - 40, top + 156 + off * 0.8)], fill=INK, width=3)
        burin(d, bx + 150, top + 95, 1.0)
        arrow(d, (bx + 150, top + 112), (bx + 150, top + 138), RED, 4, 12)
        # 3: the splinter lifted out of its grooves
        bx = xs[2]
        d.polygon([(bx + 24, top + 164), (bx + size - 20, top + 168), (bx + size - 20, top + 178), (bx + 24, top + 190)], fill=ANT, outline=INK)
        d.rectangle([bx + 24, top + 186, bx + 34, top + 194], fill=ANT_D)
        d.polygon([(bx + 40, top + 132), (bx + size - 36, top + 120), (bx + size - 30, top + 134), (bx + 40, top + 150)], fill=CORE, outline=INK)
        d.polygon([(bx + 40, top + 120), (bx + size - 40, top + 100), (bx + size - 36, top + 114), (bx + 44, top + 136)], fill=ANT_L, outline=INK)
        arrow(d, (bx + 120, top + 90), (bx + 120, top + 60), RED, 4, 12)
        # 4: blanks and what they become
        bx = xs[3]
        for k in range(3):
            y = top + 40 + k * 22
            d.polygon([(bx + 26, y), (bx + 150, y), (bx + 170, y + 5), (bx + 150, y + 10), (bx + 26, y + 10)], fill=ANT_L, outline=INK)
        # a hook
        hx, hy = bx + 70, top + 205
        d.line([(hx, hy - 38), (hx, hy), (hx + 22, hy + 12), (hx + 36, hy - 6), (hx + 36, hy - 26)], fill=INK, width=13)
        d.line([(hx, hy - 38), (hx, hy), (hx + 22, hy + 12), (hx + 36, hy - 6), (hx + 36, hy - 26)], fill=ANT_L, width=8)
        d.polygon([(hx + 36, hy - 26), (hx + 28, hy - 18), (hx + 36, hy - 14)], fill=ANT_L, outline=INK)
        # a barbed point
        px, py = bx + 130, top + 200
        d.polygon([(px, py + 18), (px + 14, py - 40), (px + 28, py + 18)], fill=ANT_L, outline=INK)
        for k in range(3):
            yy = py + 10 - k * 18
            d.polygon([(px + 2 + k * 3, yy), (px - 10 + k * 2, yy + 12), (px + 4 + k * 3, yy + 9)], fill=ANT_L, outline=INK)
            d.polygon([(px + 26 - k * 3, yy), (px + 38 - k * 2, yy + 12), (px + 24 - k * 3, yy + 9)], fill=ANT_L, outline=INK)
        label(d, (W // 2, 460), "a burin is a flake with a chisel corner: knap one from a sharp flake", 19, INK)
        label(d, (W // 2, 490), "bone splinters work the same way, as blanks for hooks", 17, SOFT)
        return im

    return {"groove_splinter": groove_split}
