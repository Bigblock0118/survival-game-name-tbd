"""More field guide diagrams (preview v2), in the same ink-on-parchment style as
guide_art.py, which passes itself in as `g` for its palette and helpers.
No numbers with units: the guide text carries those through Units."""
import math
import random


def pictures(g):
    W, H = g.W, g.H
    INK, SOFT, RED, GOLD, GREEN = g.INK, g.SOFT, g.RED, g.GOLD, g.GREEN
    DIRT, WOOD, BARK, SKY, STONE, PAPER = g.DIRT, g.WOOD, g.BARK, g.SKY, g.STONE, g.PAPER
    label, arrow, step_num = g.label, g.arrow, g.step_num
    GRASS = (112, 124, 74)
    LOOSE = (160, 124, 88)
    WATER = (120, 150, 164)
    CLAY = (168, 150, 130)
    FIRE = [(200, 80, 30), (230, 140, 40), (240, 200, 90)]

    def caption(d, cx, title, sub=""):
        label(d, (cx, 462), title, 26, bold=True)
        if sub:
            label(d, (cx, 494), sub, 19, SOFT)

    def flame(d, x, y, s=36):
        for k, c in enumerate(FIRE):
            w = s - k * s // 3.5
            d.polygon([(x - w, y), (x, y - s * 2 + k * s // 2.5), (x + w, y)], fill=c)

    def stick(d, a, b, w=7, fill=WOOD):
        d.line([a, b], fill=INK, width=w + 4)
        d.line([a, b], fill=fill, width=w)

    # --- digging: loosen cell by cell, then scoop --------------------------------
    def digging():
        im, d = g.paper(11)
        label(d, (W // 2, 40), "Digging: loosen first, then scoop", 34, bold=True)
        cell = 70
        for p, (cx, title, sub) in enumerate([(220, "1. Loosen", "swing at one cell"), (600, "2. Scoop", "hold E, or use a spade"),
                                               (980, "A hole", "water fills it beside a stream")]):
            x0, y0 = cx - 2 * cell, 150
            for r in range(4):
                for c in range(4):
                    x, y = x0 + c * cell, y0 + r * cell
                    top = r == 0
                    fill = GRASS if top else DIRT
                    gone = (p == 1 and r == 0 and c == 1) or (p == 2 and r < 2 and c in (1, 2))
                    loose = p == 0 and r == 0 and c == 1
                    if gone:
                        fill = WATER if p == 2 and r == 1 else PAPER
                    elif loose:
                        fill = LOOSE
                    d.rectangle([x, y, x + cell, y + cell], fill=fill, outline=INK, width=2)
                    if loose:
                        rnd = random.Random(3)
                        for _ in range(14):
                            px, py = x + rnd.randint(8, cell - 8), y + rnd.randint(8, cell - 8)
                            d.ellipse([px - 4, py - 3, px + 4, py + 3], fill=DIRT)
            if p == 0:
                stick(d, (x0 + cell * 1.5 + 70, y0 - 80), (x0 + cell * 1.5 + 10, y0 + 10), 8)
                label(d, (x0 + cell * 1.5 + 110, y0 - 70), "digging stick", 18, SOFT, anchor="lm")
            if p == 1:
                arrow(d, (x0 + cell * 1.5, y0 + 30), (x0 + cell * 1.5, y0 - 70), GREEN, 6)
                label(d, (x0 + cell * 1.5 + 18, y0 - 60), "loose dirt", 18, GREEN, anchor="lm")
            caption(d, cx, title, sub)
        return im

    # --- knapping: the panel grid --------------------------------------------------
    def knapping():
        im, d = g.paper(12)
        label(d, (W // 2, 40), "Knapping: strike the edge cells outside the outline", 32, bold=True)
        n, cell = 8, 40
        shape = {(r, c) for r in range(8) for c in range(8) if abs(c - 3.5) <= 1.5 + r * 0.25 and 1 <= r <= 7}
        flaws = {(2, 6), (5, 1)}
        for p, cx in enumerate([300, 860]):
            x0, y0 = cx - n * cell // 2, 110
            for r in range(n):
                for c in range(n):
                    x, y = x0 + c * cell, y0 + r * cell
                    keep = (r, c) in shape
                    removed = p == 1 and not keep
                    fill = PAPER if removed else STONE
                    if not removed and (r, c) in flaws:
                        fill = (176, 110, 92)
                    d.rectangle([x, y, x + cell, y + cell], fill=fill, outline=SOFT if removed else INK, width=1)
            # outline
            for (r, c) in shape:
                x, y = x0 + c * cell, y0 + r * cell
                for dr, dc, seg in [(-1, 0, [(x, y), (x + cell, y)]), (1, 0, [(x, y + cell), (x + cell, y + cell)]),
                                    (0, -1, [(x, y), (x, y + cell)]), (0, 1, [(x + cell, y), (x + cell, y + cell)])]:
                    if (r + dr, c + dc) not in shape:
                        d.line(seg, fill=GOLD, width=4)
            if p == 0:
                hx, hy = x0 + 7 * cell + cell // 2, y0 + 2 * cell + cell // 2
                d.ellipse([hx - 14, hy - 14, hx + 14, hy + 14], outline=RED, width=4)
                label(d, (x0 + n * cell + 20, y0 + 2 * cell + 20), "risky: a flaw is near", 18, RED, anchor="lm")
                label(d, (x0 + n * cell + 20, y0 + 5 * cell + 20), "strike from the edge in", 18, SOFT, anchor="lm")
        caption(d, 300, "Before", "outline over the stone; flaws show red")
        caption(d, 860, "Finished", "everything outside the outline struck off")
        arrow(d, (520, 270), (620, 270), INK, 5)
        return im

    # --- fire stages ---------------------------------------------------------------
    def fire_stages():
        im, d = g.paper(13)
        label(d, (W // 2, 40), "Building a fire, stage by stage", 34, bold=True)
        gy = 330
        xs = [110, 300, 490, 680, 870, 1070]
        names = ["Laid", "Tinder", "Kindling", "Fuel", "Embers", "Out"]
        subs = ["tinder bundle down", "lit with a drill", "sticks catch", "timber burns", "glowing, low heat", "a fire pit and ash"]
        for i, x in enumerate(xs):
            d.line([(x - 80, gy), (x + 80, gy)], fill=INK, width=3)
            for k in range(7):
                a = math.pi * k / 6
                sx, sy = x + 70 * math.cos(a), gy + 6
                d.ellipse([sx - 12, sy - 8, sx + 12, sy + 8], fill=STONE, outline=INK, width=2)
            if i <= 3:
                d.ellipse([x - 26, gy - 22, x + 26, gy], fill=(190, 170, 110), outline=INK, width=2)
            if i >= 2 and i <= 3:
                for k in range(-2, 3):
                    stick(d, (x + k * 12 - 25, gy - 4), (x + k * 6, gy - 60), 4)
            if i == 3:
                stick(d, (x - 55, gy - 10), (x - 5, gy - 85), 12, BARK)
                stick(d, (x + 55, gy - 10), (x + 5, gy - 85), 12, BARK)
            if i == 1:
                flame(d, x, gy - 18, 16)
            if i == 2:
                flame(d, x, gy - 20, 30)
            if i == 3:
                flame(d, x, gy - 20, 44)
            if i == 4:
                for k in range(9):
                    ex = x - 40 + k * 10
                    d.ellipse([ex - 7, gy - 14, ex + 7, gy], fill=(210, 90, 40) if k % 2 else (150, 60, 30))
            if i == 5:
                d.ellipse([x - 45, gy - 14, x + 45, gy + 2], fill=(170, 166, 160), outline=SOFT)
            label(d, (x, 400), names[i], 24, bold=True)
            label(d, (x, 430), subs[i], 16, SOFT)
            if i < 5:
                arrow(d, (x + 70, 200), (x + 110, 200), SOFT, 3, 12)
        label(d, (W // 2, 480), "Only dry wood catches from tinder or kindling: seasoned or dead wood.", 20, SOFT)
        return im

    # --- beams and rafters -----------------------------------------------------------
    def beams():
        im, d = g.paper(14)
        label(d, (W // 2, 40), "Beams and rafters: click the start, then the end", 32, bold=True)
        gy = 420
        d.line([(30, gy), (W - 30, gy)], fill=INK, width=4)
        # posts
        for x in (160, 520):
            d.rectangle([x - 14, 220, x + 14, gy], fill=WOOD, outline=INK, width=3)
        # level beam
        d.rectangle([146, 206, 534, 230], fill=BARK, outline=INK, width=3)
        step_num(d, (160, 180), 1)
        step_num(d, (520, 180), 2)
        caption(d, 340, "Ended level: a beam", "spans post to post")
        # rafters
        x0, x1 = 700, 1140
        d.rectangle([x0 - 14, 260, x0 + 14, gy], fill=WOOD, outline=INK, width=3)
        d.rectangle([x1 - 14, 260, x1 + 14, gy], fill=WOOD, outline=INK, width=3)
        ridge = ((x0 + x1) // 2, 110)
        for x in (x0, x1):
            d.line([(x, 260), ridge], fill=INK, width=16)
            d.line([(x, 260), ridge], fill=BARK, width=10)
        d.ellipse([ridge[0] - 16, ridge[1] - 16, ridge[0] + 16, ridge[1] + 16], fill=WOOD, outline=INK, width=3)
        step_num(d, (x0 - 40, 250), 1)
        step_num(d, (ridge[0] + 40, 96), 2)
        label(d, (ridge[0], 230), "C picks the pitch", 18, SOFT)
        caption(d, (x0 + x1) // 2, "Ended higher: a rafter", "pitched from the eave to the ridge")
        return im

    # --- roof corners: hips and valleys (top-down) -------------------------------------
    def roof_corners():
        im, d = g.paper(15)
        label(d, (W // 2, 40), "Roof corners, seen from above", 34, bold=True)
        s = 64

        def slope(x, y, direc, fill=(176, 156, 100)):
            d.rectangle([x, y, x + s, y + s], fill=fill, outline=INK, width=2)
            cx, cy = x + s // 2, y + s // 2
            dx, dy = {"n": (0, -1), "s": (0, 1), "e": (1, 0), "w": (-1, 0)}[direc]
            arrow(d, (cx - dx * 18, cy - dy * 18), (cx + dx * 18, cy + dy * 18), SOFT, 3, 10)

        # hip: rows rising north (bottom) and west (right side) meet at an outer corner
        x0, y0 = 120, 120
        for c in range(4):
            slope(x0 + c * s, y0 + 3 * s, "n")
        for r in range(3):
            slope(x0 + 4 * s, y0 + r * s, "w")
        d.rectangle([x0 + 4 * s, y0 + 3 * s, x0 + 5 * s, y0 + 4 * s], fill=(200, 170, 96), outline=RED, width=4)
        d.line([(x0 + 4 * s, y0 + 3 * s), (x0 + 5 * s, y0 + 4 * s)], fill=RED, width=3)
        caption(d, x0 + 2.5 * s, "Hip (outer corner)", "two rows turn round the outside")
        # valley: an L-shaped roof, rows meeting at an inner corner
        x0 = 700
        for c in range(5):
            slope(x0 + c * s, y0, "s")
        for r in range(1, 4):
            slope(x0, y0 + r * s, "e")
        d.rectangle([x0, y0, x0 + s, y0 + s], fill=(150, 130, 84), outline=RED, width=4)
        d.line([(x0, y0), (x0 + s, y0 + s)], fill=RED, width=3)
        caption(d, x0 + 2.5 * s, "Valley (inner corner)", "two rows meet in an inside angle")
        label(d, (W // 2, 90), "Lay a covering beside a roof piece where a row rising the other way meets it.", 19, SOFT)
        return im

    # --- weaving: over and under ---------------------------------------------------------
    def weaving():
        im, d = g.paper(16)
        label(d, (W // 2, 40), "Weaving: over (left click) and under (right click)", 32, bold=True)
        rows = ["XOXOXO", "OXOXOX", "XOXOXO", "OXOXOX"]
        cell = 62
        x0, y0 = 120, 120
        for c in range(6):
            x = x0 + c * cell + cell // 2
            d.rectangle([x - 10, y0 - 20, x + 10, y0 + 4 * cell + 20], fill=WOOD, outline=INK, width=2)
        for r, row in enumerate(rows):
            y = y0 + r * cell + cell // 2
            for c, ch in enumerate(row):
                x = x0 + c * cell
                if r < 3:
                    if ch == "X":
                        d.rectangle([x, y - 12, x + cell, y + 12], fill=(196, 172, 110), outline=INK, width=2)
                    else:
                        d.rectangle([x, y - 12, x + cell, y + 12], fill=(196, 172, 110), outline=INK, width=2)
                        xc = x + cell // 2
                        d.rectangle([xc - 10, y - 14, xc + 10, y + 14], fill=WOOD, outline=INK, width=2)
                label(d, (x0 + 6 * cell + 40 + c * 34, y), ch, 24, GREEN if r < 3 else SOFT, bold=True)
        label(d, (x0 + 6 * cell + 40 + 3 * 34, y0 - 10), "the pattern", 18, SOFT)
        label(d, (800, 420), "X over: in front    O under: behind", 20, anchor="mm")
        
        label(d, (960, 200), "Work each row", 20, SOFT, anchor="lm")
        label(d, (960, 228), "left to right.", 20, SOFT, anchor="lm")
        label(d, (960, 280), "Too many wrong", 20, RED, anchor="lm")
        label(d, (960, 308), "crossings and", 20, RED, anchor="lm")
        label(d, (960, 336), "the row unpicks.", 20, RED, anchor="lm")
        caption(d, 330, "Rows done, the last one still to weave")
        return im

    # --- pottery: coil rows and the pit firing ----------------------------------------------
    def pottery():
        im, d = g.paper(17)
        label(d, (W // 2, 40), "Pottery: coil the wall, dry it, fire it in a pit", 32, bold=True)
        # coil rows, side view of a pot wall
        base, ch, cx0 = 400, 34, 200
        for r, w in enumerate([2, 3, 4, 4, 3, 3]):
            y = base - (r + 1) * ch
            smoothed = r < 4
            fill = CLAY if smoothed else (184, 166, 146)
            d.rounded_rectangle([cx0 - w * 30, y, cx0 + w * 30, y + ch], 4 if smoothed else 16, fill=fill, outline=INK, width=2)
        label(d, (cx0, base - 6 * ch - 26), "unsmoothed coils on top", 18, RED)
        label(d, (cx0 + 60, 110), "left click lays a coil, right click smooths it", 17, SOFT)
        caption(d, cx0, "1. Coil, base first", "each row no more than a cell wider")
        # drying
        cx = 580
        d.polygon([(cx - 60, 400), (cx - 80, 300), (cx - 50, 250), (cx + 50, 250), (cx + 80, 300), (cx + 60, 400)], fill=(196, 178, 152), outline=INK)
        label(d, (cx, 220), "greenware dries", 18, SOFT)
        caption(d, cx, "2. Dry it", "slowly; too near a fire it cracks")
        # pit firing
        cx, gy = 960, 330
        d.line([(800, gy), (1120, gy)], fill=INK, width=3)
        d.pieslice([cx - 130, gy - 60, cx + 130, gy + 80], 0, 180, fill=DIRT, outline=INK, width=3)
        d.polygon([(cx - 40, gy + 30), (cx - 52, gy - 20), (cx - 30, gy - 44), (cx + 30, gy - 44), (cx + 52, gy - 20), (cx + 40, gy + 30)], fill=(150, 110, 86), outline=INK)
        for k in range(-5, 6):
            d.line([(cx + k * 18, gy - 50), (cx + k * 22, gy + 30)], fill=(150, 150, 80), width=3)
        flame(d, cx - 90, gy - 4, 26)
        flame(d, cx + 90, gy - 4, 26)
        label(d, (cx, gy - 120), "packed with cut grass", 18, SOFT)
        caption(d, cx, "3. Fire it in a pit", "E lifts it out once cool")
        return im

    # --- pit trap ---------------------------------------------------------------------------
    def pit_trap():
        im, d = g.paper(18)
        label(d, (W // 2, 40), "A pit trap (side view)", 34, bold=True)
        gy = 220
        d.rectangle([30, gy, W - 30, H - 30], fill=DIRT)
        d.line([(30, gy), (W - 30, gy)], fill=INK, width=4)
        d.rectangle([30, gy - 10, W - 30, gy], fill=GRASS)
        px0, px1, depth = 470, 730, 180
        d.rectangle([px0, gy, px1, gy + depth], fill=PAPER, outline=INK, width=3)
        for k in range(9):
            x = px0 - 10 + k * 34
            stick(d, (x, gy - 4), (x + 20, gy - 4), 6)
        d.rectangle([px0 - 20, gy - 16, px1 + 20, gy - 6], fill=(150, 150, 90), outline=INK, width=2)
        label(d, ((px0 + px1) // 2, gy - 40), "pit cover: sticks and grass", 20, SOFT)
        arrow(d, (px1 + 60, gy), (px1 + 60, gy + depth), PAPER, 3, 12)
        arrow(d, (px1 + 60, gy + depth), (px1 + 60, gy), PAPER, 3, 12)
        label(d, (px1 + 80, gy + depth // 2), "dug deep enough first", 19, PAPER, anchor="lm")
        # fence arms
        label(d, (240, gy - 100), "drive fence arm", 20, anchor="mm")
        label(d, (960, gy - 100), "drive fence arm", 20, anchor="mm")
        for x in (120, 200, 280, 360, 840, 920, 1000, 1080):
            d.rectangle([x - 6, gy - 70, x + 6, gy], fill=WOOD, outline=INK, width=2)
        d.line([(114, gy - 50), (366, gy - 50)], fill=BARK, width=5)
        d.line([(834, gy - 50), (1086, gy - 50)], fill=BARK, width=5)
        label(d, (W // 2, 440), "Deer and boar walk onto the cover and fall in;", 20, PAPER)
        label(d, (W // 2, 468), "two fence arms meeting at the pit steer them to it.", 20, PAPER)
        return im

    # --- cellar -------------------------------------------------------------------------------
    def cellar():
        im, d = g.paper(19)
        label(d, (W // 2, 40), "A cellar: a closed room dug well below the ground", 32, bold=True)
        gy = 170
        d.rectangle([30, gy, W - 30, H - 30], fill=DIRT)
        d.rectangle([30, gy - 10, W - 30, gy], fill=GRASS)
        d.line([(30, gy), (W - 30, gy)], fill=INK, width=4)
        x0, x1, floor = 380, 820, 420
        d.rectangle([x0, gy + 120, x1, floor], fill=(214, 200, 172), outline=INK, width=4)
        # shaft and door
        d.rectangle([x1 - 90, gy, x1 - 40, gy + 120], fill=(214, 200, 172), outline=INK, width=3)
        d.rectangle([x1 - 96, gy - 8, x1 - 34, gy + 4], fill=WOOD, outline=INK, width=2)
        label(d, (x1 - 20, gy - 30), "a door, no open gaps", 19, INK, anchor="lm")
        # storage
        for k, x in enumerate((420, 520, 620)):
            d.rectangle([x, floor - 60, x + 70, floor], fill=BARK if k != 1 else CLAY, outline=INK, width=2)
        label(d, (560, floor - 80), "food in placed storage", 18, SOFT)
        arrow(d, (300, gy + 6), (300, floor), PAPER, 3, 12)
        arrow(d, (300, floor), (300, gy + 6), PAPER, 3, 12)
        label(d, (280, (gy + floor) // 2), "floor deep below", 19, PAPER, anchor="rm")
        label(d, (280, (gy + floor) // 2 + 26), "the ground around", 19, PAPER, anchor="rm")
        label(d, (W // 2, 465), "Food inside keeps close to the steady cool of the deep ground.", 20, PAPER)
        return im

    # --- kept animals: a pen of hurdles (top-down) ------------------------------------------------
    def pen():
        im, d = g.paper(20)
        label(d, (W // 2, 40), "Keeping animals: a pen of hurdles", 34, bold=True)
        x0, y0, n, s = 200, 110, 5, 64
        d.rectangle([x0, y0, x0 + n * s, y0 + n * s], fill=(176, 186, 130))
        for k in range(n):
            for (a, b) in [((x0 + k * s, y0), (x0 + (k + 1) * s, y0)), ((x0 + k * s, y0 + n * s), (x0 + (k + 1) * s, y0 + n * s)),
                           ((x0, y0 + k * s), (x0, y0 + (k + 1) * s)), ((x0 + n * s, y0 + k * s), (x0 + n * s, y0 + (k + 1) * s))]:
                d.line([a, b], fill=INK, width=12)
                d.line([a, b], fill=(170, 140, 90), width=7)
        for (ax, ay) in [(290, 230), (380, 300), (330, 360)]:
            d.ellipse([ax - 26, ay - 16, ax + 26, ay + 16], fill=(150, 120, 90), outline=INK, width=2)
            d.ellipse([ax + 18, ay - 12, ax + 36, ay + 4], fill=(150, 120, 90), outline=INK, width=2)
        d.rectangle([x0 + 20, y0 + 20, x0 + 70, y0 + 50], fill=WATER, outline=INK, width=2)
        label(d, (x0 + n * s // 2, y0 + n * s + 30), "hurdles all round, water inside", 19, SOFT)
        lines = [("Grab a young one with E, or take a live catch", INK), ("from a box trap. Its mother turns on you.", SOFT),
                 ("Right-click it onto the ground inside the pen.", INK), ("Right-click food onto it to feed it.", INK),
                 ("Unpenned it runs off; unfed it dies.", RED), ("Fed and kept, it grows up and breeds;", INK),
                 ("a wolf pup fed often grows tame into a dog.", SOFT)]
        for i, (t, c) in enumerate(lines):
            label(d, (640, 140 + i * 40), t, 21, c, anchor="lm")
        return im

    # --- seasons: the year as a wheel -----------------------------------------------------------
    def seasons():
        im, d = g.paper(21)
        label(d, (W // 2, 40), "The year: four seasons of three months", 34, bold=True)
        cx, cy, r = 360, 290, 180
        cols = [(150, 170, 100), (190, 170, 80), (180, 120, 70), (150, 160, 180)]
        names = ["Spring", "Summer", "Autumn", "Winter"]
        for i in range(4):
            a0 = -90 + i * 90
            d.pieslice([cx - r, cy - r, cx + r, cy + r], a0, a0 + 90, fill=cols[i], outline=INK, width=3)
            for m in range(1, 3):
                a = math.radians(a0 + m * 30)
                d.line([(cx, cy), (cx + r * math.cos(a), cy + r * math.sin(a))], fill=SOFT, width=1)
            a = math.radians(a0 + 45)
            label(d, (cx + r * 0.62 * math.cos(a), cy + r * 0.62 * math.sin(a)), names[i], 24, bold=True)
        d.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=PAPER, outline=INK, width=2)
        a = math.radians(-90 + 8 / 112 * 360)
        d.line([(cx, cy), (cx + (r + 26) * math.cos(a), cy + (r + 26) * math.sin(a))], fill=RED, width=4)
        label(d, (cx + (r + 50) * math.cos(a) + 40, cy + (r + 50) * math.sin(a)), "you start here", 19, RED, anchor="lm")
        txt = [("Each month is early, mid or late in its season.", INK), ("Days are longest at midsummer, shortest in winter.", INK),
               ("Plants flower and seed in their own months;", INK), ("growth slows in autumn and stops in winter.", SOFT),
               ("Further north is colder, further south warmer.", INK), ("Tab: Surroundings shows the date and region.", SOFT)]
        for i, (t, c) in enumerate(txt):
            label(d, (620, 160 + i * 44), t, 21, c, anchor="lm")
        return im

    # --- wounds: following a blood trail ----------------------------------------------------------
    def blood_trail():
        im, d = g.paper(22)
        label(d, (W // 2, 40), "Wounded game: follow the blood", 34, bold=True)
        pts = [(140, 380), (300, 330), (450, 360), (600, 280), (760, 300), (900, 220)]
        rnd = random.Random(5)
        for i in range(len(pts) - 1):
            (ax, ay), (bx, by) = pts[i], pts[i + 1]
            for k in range(5):
                t = k / 5
                x, y = ax + (bx - ax) * t + rnd.randint(-8, 8), ay + (by - ay) * t + rnd.randint(-8, 8)
                rr = rnd.randint(4, 8)
                d.ellipse([x - rr, y - rr * 0.7, x + rr, y + rr * 0.7], fill=RED)
        # hunter at the start, deer ahead lying down
        d.ellipse([100, 360, 140, 400], fill=SOFT, outline=INK, width=2)
        label(d, (120, 420), "you", 20, SOFT)
        d.ellipse([940, 190, 1040, 240], fill=(150, 110, 76), outline=INK, width=3)
        d.ellipse([1030, 180, 1070, 214], fill=(150, 110, 76), outline=INK, width=3)
        label(d, (1000, 270), "brought down ahead", 20)
        label(d, (W // 2, 440), "A hit that doesn't kill makes it bleed and slow. A bad wound brings it down;", 20, SOFT)
        label(d, (W // 2, 470), "a light one clots and the trail ends.", 20, SOFT)
        return im

    # --- half steps: the ground in half-block steps -------------------------------------------------
    def half_steps():
        im, d = g.paper(23)
        label(d, (W // 2, 40), "The ground rises in half-block steps", 34, bold=True)
        s = 70
        heights = [2, 2, 2.5, 3, 3.5, 3.5, 4, 4.5, 5, 5, 5, 5.5, 6, 6.5, 6.5]
        x0, base = 70, 440
        for i, h in enumerate(heights):
            x = x0 + i * s
            full = int(h)
            for k in range(full):
                y = base - (k + 1) * s // 1.4
                d.rectangle([x, y, x + s, y + s // 1.4], fill=DIRT, outline=INK, width=2)
            top = base - full * s // 1.4
            if h > full:
                d.rectangle([x, top - s // 2.8, x + s, top], fill=GRASS, outline=INK, width=2)
            else:
                d.rectangle([x, top, x + s, top + 10], fill=GRASS)
        label(d, (W // 2, 100), "A half-height grass or dirt block sits where the ground is halfway up.", 21, SOFT)
        label(d, (W // 2, 130), "You walk up half steps without jumping.", 21, SOFT)
        label(d, (W // 2, 480), "Digging one breaks it into cells like any block; fill or dig it level before building on it.", 19, SOFT)
        return im

    # --- stump and log marks ---------------------------------------------------------------------------
    def stump_marks():
        im, d = g.paper(24)
        label(d, (W // 2, 40), "Reading the wood: what stumps and logs show", 32, bold=True)
        # stump side view with notch, step and hinge
        cx, gy = 300, 400
        d.line([(80, gy), (520, gy)], fill=INK, width=3)
        d.rectangle([cx - 110, gy - 160, cx + 110, gy], fill=BARK, outline=INK, width=4)
        d.polygon([(cx + 110, gy - 160), (cx + 30, gy - 160), (cx + 110, gy - 110)], fill=PAPER, outline=INK)
        d.rectangle([cx - 110, gy - 175, cx - 10, gy - 160], fill=WOOD, outline=INK, width=3)
        for k in range(6):
            x = cx - 5 + k * 6
            d.line([(x, gy - 160), (x + 3, gy - 178)], fill=(90, 68, 46), width=3)
        label(d, (cx + 150, gy - 140), "notch: the side it fell to", 18, RED, anchor="lm")
        label(d, (cx - 120, gy - 200), "back cut step", 18, anchor="lm")
        label(d, (cx + 10, gy - 210), "torn hinge", 18, SOFT, anchor="lm")
        caption(d, cx, "A felled stump", "shows how the tree was brought down")
        # log end with split lines
        cx, cy = 880, 250
        d.ellipse([cx - 130, cy - 130, cx + 130, cy + 130], fill=WOOD, outline=INK, width=5)
        for k in range(1, 4):
            rr = 130 * k / 4
            d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=(126, 92, 56), width=2)
        for a in (20, 110, 200, 290):
            t = math.radians(a)
            d.line([(cx, cy), (cx + 125 * math.cos(t), cy + 125 * math.sin(t))], fill=RED, width=3)
        caption(d, cx, "A log's end", "the lines show where it will split")
        return im

    # --- panning for copper ------------------------------------------------------------------
    def panning():
        im, d = g.paper(19)
        GREEN = (54, 150, 104)  # malachite
        label(d, (W // 2, 40), "Panning: follow the green upstream", 34, bold=True)
        # plan view of a stream with an outcrop upstream
        d.rectangle([40, 90, 700, 420], fill=GRASS)
        pts = [(120, 90), (170, 170), (250, 230), (360, 270), (480, 320), (590, 380), (640, 420)]
        d.line(pts, fill=INK, width=46)
        d.line(pts, fill=WATER, width=40)
        d.ellipse([60, 100, 200, 190], fill=STONE, outline=INK, width=3)
        for k in range(7):
            x, y = 90 + k * 15, 125 + (k % 3) * 14
            d.ellipse([x - 7, y - 5, x + 7, y + 5], fill=GREEN)
        label(d, (210, 120), "green-stained rock", 18, anchor="lm")
        for (x, y), r in [((250, 230), 0.8), ((360, 270), 0.5), ((480, 320), 0.25), ((590, 380), 0.08)]:
            n = int(r * 10) + 1
            rnd = random.Random(x)
            for _ in range(n):
                px, py = x + rnd.randint(-14, 14), y + rnd.randint(-9, 9)
                d.ellipse([px - 4, py - 4, px + 4, py + 4], fill=GREEN)
        arrow(d, (600, 300), (330, 180), RED, 4, 14)
        label(d, (520, 210), "richer upstream", 20, RED)
        caption(d, 370, "Read the colour", "each panful says how much copper lies upstream")
        # the pan, side view
        cx, cy = 960, 270
        d.chord([cx - 170, cy - 70, cx + 170, cy + 70], 0, 180, fill=WOOD, outline=INK, width=4)
        d.chord([cx - 150, cy - 50, cx + 150, cy + 50], 0, 180, fill=(150, 140, 120))
        for k in range(6):
            x = cx + 40 + k * 14
            d.ellipse([x - 5, cy + 20 - k % 2 * 6, x + 5, cy + 30 - k % 2 * 6], fill=GREEN)
        d.ellipse([cx + 10, cy + 18, cx + 24, cy + 30], fill=GOLD, outline=INK)
        for k in range(3):
            d.arc([cx - 120 + k * 20, cy - 120 + k * 10, cx + 120 - k * 20, cy - 30 + k * 10], 200, 340, fill=SOFT, width=3)
        label(d, (cx, cy - 140), "swirl it in shallow water", 19, SOFT)
        label(d, (cx + 40, cy + 90), "green grains, now and then a nugget", 18, anchor="mm")
        caption(d, cx, "Swirl a panful", "over sand or gravel, right click")
        return im

    # --- charcoal clamp ----------------------------------------------------------------------
    def charcoal_clamp():
        im, d = g.paper(20)
        label(d, (W // 2, 40), "A charcoal clamp: wood under earth", 34, bold=True)
        gy = 360
        for p, (cx, title, sub) in enumerate([(220, "1. Stack the wood", "a woodpile, in a pit if you like"),
                                               (600, "2. Heap on earth, light it", "dirt, sand or sod over it all"),
                                               (980, "3. Wait, let it cool", "E opens it: charcoal")]):
            d.line([(cx - 180, gy), (cx + 180, gy)], fill=INK, width=3)
            if p < 2:
                for r in range(3):
                    for c in range(4 - r):
                        x = cx - 90 + r * 30 + c * 60
                        y = gy - 28 - r * 40
                        d.ellipse([x - 28, y - 20, x + 28, y + 20], fill=WOOD, outline=INK, width=2)
            if p >= 1:
                d.pieslice([cx - 170, gy - 190, cx + 170, gy + 190], 180, 360, fill=DIRT if p == 1 else (120, 96, 70), outline=INK, width=3)
            if p == 1:
                flame(d, cx - 150, gy - 6, 18)
                arrow(d, (cx - 220, gy - 100), (cx - 160, gy - 30), RED, 4, 12)
                label(d, (cx - 225, gy - 120), "ember or torch", 17, RED)
                for k in range(3):
                    d.ellipse([cx - 10 + k * 14, gy - 230 - k * 30, cx + 20 + k * 18, gy - 205 - k * 30], fill=(190, 186, 176))
            if p == 2:
                d.pieslice([cx - 150, gy - 170, cx + 150, gy + 170], 270, 360, fill=(70, 60, 50))
                for r in range(3):
                    for c in range(4 - r):
                        x = cx - 90 + r * 30 + c * 60
                        y = gy - 28 - r * 40
                        if x > cx + 20:
                            d.ellipse([x - 24, y - 17, x + 24, y + 17], fill=(30, 28, 26), outline=PAPER, width=2)
                label(d, (cx + 60, gy - 200), "cut away", 17, SOFT)
            caption(d, cx, title, sub)
        label(d, (W // 2, 420), "Too little earth and the wood burns away to ash.", 20, RED)
        return im

    return {"digging": digging, "knapping": knapping, "fire_stages": fire_stages, "beams": beams,
            "roof_corners": roof_corners, "weaving": weaving, "pottery": pottery, "pit_trap": pit_trap,
            "cellar": cellar, "pen": pen, "seasons": seasons, "blood_trail": blood_trail,
            "half_steps": half_steps, "stump_marks": stump_marks,
            "panning": panning, "charcoal_clamp": charcoal_clamp}
