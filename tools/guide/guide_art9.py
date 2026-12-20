"""Field guide diagrams (preview v9): how a trail wears in (Block, 2026-12-20:
trampled paths get their own look), drawn as four squares of ground seen from
above, each a little more walked, in the same ink-on-parchment style as
guide_art.py, which passes itself in as `g`.
No numbers with units: the guide text carries those through Units."""
import math
import random

from PIL import Image, ImageDraw


def pictures(g):
    W = g.W
    INK, SOFT, GREEN = g.INK, g.SOFT, g.GREEN
    label, arrow = g.label, g.arrow
    GRASS = (112, 128, 74)
    GRASS_D = (84, 100, 52)
    STRAW = (150, 146, 92)
    EARTH = (150, 118, 86)
    EARTH_D = (118, 90, 64)
    PACK = (176, 154, 124)
    PEBBLE = (196, 186, 170)

    def blades(d, rnd, x0, y0, x1, y1, n, ang=None, length=(10, 18), cols=(GRASS_D, GRASS)):
        for _ in range(n):
            x = rnd.uniform(x0, x1)
            y = rnd.uniform(y0, y1)
            a = rnd.uniform(-math.pi / 2 - 0.5, -math.pi / 2 + 0.5) if ang is None else ang + rnd.gauss(0, 0.35)
            ln = rnd.uniform(*length)
            d.line([(x, y), (x + math.cos(a) * ln, y + math.sin(a) * ln)], fill=rnd.choice(cols), width=2)

    def ragged(rnd, x0, x1, y, amp):
        """A frayed edge line from x0 to x1 around y."""
        pts = []
        x = x0
        while x <= x1:
            pts.append((x, y + rnd.uniform(-amp, amp) + math.sin(x * 0.09) * amp * 0.6))
            x += 7
        pts.append((x1, y))
        return pts

    def trail_stages():
        im, d = g.paper(91)
        label(d, (W // 2, 40), "Trails: the more it is walked, the more it wears", 32, bold=True)
        size = 230
        top = 100
        xs = [40, 330, 620, 910]
        names = [("Grass", "untouched"), ("Trodden", "grass pressed flat"), ("Bare trail", "worn to earth, tracks"), ("Packed earth", "hard, grows nothing")]
        for i, bx in enumerate(xs):
            rnd = random.Random(40 + i)
            # each square drawn on its own, so nothing strays past its frame
            sq = Image.new("RGB", (size + 1, size + 1), GRASS)
            sd = ImageDraw.Draw(sq)
            dd = d
            d = sd
            x0, y0 = 0, 0
            x1, y1 = size, size
            blades(d, rnd, x0 + 4, y0 + 14, x1 - 4, y1 - 2, 160)
            # the path crossing the square, top to bottom, its edges frayed
            if i > 0:
                cx = (x0 + x1) / 2
                half = [0, 38, 48, 54][i]
                amp = [0, 10, 9, 6][i]
                left = [(cx - half + rnd.uniform(-amp, amp) + math.sin(y * 0.07) * amp, y) for y in range(y0, y1 + 1, 8)]
                right = [(cx + half + rnd.uniform(-amp, amp) + math.sin(y * 0.05 + 2) * amp, y) for y in range(y1, y0 - 1, -8)]
                fill = [GRASS, (126, 134, 80), EARTH, PACK][i]
                d.polygon(left + right, fill=fill)
                if i == 1:
                    # flattened blades lying along the way, earth peeping through
                    for _ in range(14):
                        ex = rnd.uniform(cx - half + 8, cx + half - 8)
                        ey = rnd.uniform(y0 + 8, y1 - 8)
                        d.ellipse([ex - 6, ey - 4, ex + 6, ey + 4], fill=EARTH)
                    blades(d, rnd, cx - half + 4, y0 + 4, cx + half - 4, y1 - 4, 120, ang=math.pi / 2,
                           length=(14, 24), cols=(STRAW, GRASS_D, GRASS))
                elif i == 2:
                    for _ in range(5):   # cloven hoof prints and a bare foot
                        px = rnd.uniform(cx - half + 14, cx + half - 14)
                        py = rnd.uniform(y0 + 16, y1 - 16)
                        d.ellipse([px - 6, py - 7, px - 1, py + 7], fill=EARTH_D)
                        d.ellipse([px + 1, py - 7, px + 6, py + 7], fill=EARTH_D)
                    d.ellipse([cx - 8, y0 + 150, cx + 8, y0 + 190], fill=EARTH_D)
                    for _ in range(8):
                        px = rnd.uniform(cx - half + 6, cx + half - 6)
                        py = rnd.uniform(y0 + 6, y1 - 6)
                        d.ellipse([px - 3, py - 2, px + 3, py + 2], fill=PEBBLE)
                    blades(d, rnd, cx - half, y0, cx + half, y1, 10, ang=0.3, length=(8, 12), cols=(STRAW,))
                else:
                    for _ in range(12):
                        px = rnd.uniform(cx - half + 6, cx + half - 6)
                        py = rnd.uniform(y0 + 6, y1 - 6)
                        d.ellipse([px - 3, py - 2, px + 3, py + 2], fill=PEBBLE)
                    for _ in range(3):   # faint cracks in the crust
                        px = rnd.uniform(cx - half + 10, cx + half - 10)
                        py = rnd.uniform(y0 + 20, y1 - 40)
                        pts = [(px, py)]
                        for _k in range(4):
                            px += rnd.uniform(-10, 10)
                            py += rnd.uniform(8, 16)
                            pts.append((px, py))
                        d.line(pts, fill=EARTH_D, width=2)
                # grass tufts nibbling at the edges
                for _ in range(18):
                    side = rnd.choice([-1, 1])
                    ex = cx + side * (half + rnd.uniform(-10, 4))
                    ey = rnd.uniform(y0 + 4, y1 - 4)
                    blades(d, rnd, ex - 3, ey - 3, ex + 3, ey + 3, 3, length=(6, 10))
            d = dd
            im.paste(sq, (bx, top))
            x0, x1 = bx, bx + size
            y0, y1 = top, top + size
            d.rectangle([x0, y0, x1, y1], outline=INK, width=3)
            label(d, ((x0 + x1) // 2, y1 + 34), names[i][0], 25, bold=True)
            label(d, ((x0 + x1) // 2, y1 + 64), names[i][1], 18, SOFT)
            if i < 3:
                arrow(d, (x1 + 10, top + size // 2), (x1 + 50, top + size // 2), INK, 5, 14)
        label(d, (600, 430), "more walking: each stage takes far longer than the last", 19, INK)
        arrow(d, (120, 450), (1080, 450), INK, 4, 16)
        label(d, (600, 478), "left alone, it fades back and the grass returns", 17, SOFT)
        arrow(d, (1080, 496), (120, 496), SOFT, 3, 12)
        return im

    return {"trail_stages": trail_stages}
