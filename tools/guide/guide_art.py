"""Field guide diagrams (preview v1): ink-on-parchment sketches that show a mechanic.
Drawn at 1200x520 (shown 600 wide in game). No numbers with units in the art:
the guide text carries those through Units."""
import math, random, sys, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H = 1200, 520
PAPER = (222, 210, 182)
INK = (58, 46, 34)
SOFT = (120, 104, 84)
RED = (160, 62, 40)
GOLD = (176, 132, 52)
GREEN = (104, 116, 70)
DIRT = (132, 98, 66)
WOOD = (150, 112, 70)
BARK = (112, 86, 60)
SKY = (196, 204, 196)
STONE = (150, 146, 136)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf"
FONTB = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"


def font(sz, bold=False):
    return ImageFont.truetype(FONTB if bold else FONT, sz)


def paper(seed):
    rnd = random.Random(seed)
    im = Image.new("RGB", (W, H), PAPER)
    px = im.load()
    for y in range(H):
        for x in range(W):
            n = rnd.randint(-6, 6)
            r, g, b = PAPER
            px[x, y] = (r + n, g + n, b + n - 2)
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    d = ImageDraw.Draw(im)
    d.rectangle([6, 6, W - 7, H - 7], outline=SOFT, width=3)
    return im, d


def label(d, xy, text, sz=26, fill=INK, anchor="mm", bold=False):
    d.text(xy, text, font=font(sz, bold), fill=fill, anchor=anchor)


def arrow(d, a, b, fill=INK, w=5, head=18):
    d.line([a, b], fill=fill, width=w)
    ang = math.atan2(b[1] - a[1], b[0] - a[0])
    p1 = (b[0] - head * math.cos(ang - 0.45), b[1] - head * math.sin(ang - 0.45))
    p2 = (b[0] - head * math.cos(ang + 0.45), b[1] - head * math.sin(ang + 0.45))
    d.polygon([b, p1, p2], fill=fill)


def step_num(d, xy, n):
    x, y = xy
    d.ellipse([x - 20, y - 20, x + 20, y + 20], fill=INK)
    label(d, xy, str(n), 24, PAPER, bold=True)


# --- felling: top-down trunk, notch on the fall side, back cut opposite -----
def felling():
    im, d = paper(1)
    label(d, (W // 2, 40), "Felling: notch first, then the back cut", 34, bold=True)
    panels = [(220, "1. Notch", "on the side it should fall"), (600, "2. Back cut", "from the opposite side"), (980, "3. It falls", "toward the notch")]
    for cx, t, sub in panels:
        label(d, (cx, 470), t, 28, bold=True)
        label(d, (cx, 500), sub, 20, SOFT)
    cy = 260
    r = 95
    for i, (cx, _, _) in enumerate(panels[:2]):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=WOOD, outline=INK, width=5)
        for k in range(1, 4):
            rr = r * k / 4
            d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=(126, 92, 56), width=2)
        # notch: a wedge cut into the right (fall) side
        d.polygon([(cx + r + 4, cy - 55), (cx + 25, cy), (cx + r + 4, cy + 55)], fill=PAPER, outline=INK)
        arrow(d, (cx + 120, cy), (cx + 175, cy), GREEN, 6)
        label(d, (cx + 150, cy - 30), "fall", 22, GREEN)
        if i == 1:
            d.line([(cx - r - 10, cy - 8), (cx - 5, cy - 8)], fill=RED, width=8)
            arrow(d, (cx - r - 70, cy - 8), (cx - r - 14, cy - 8), RED, 5)
            label(d, (cx - r - 40, cy - 40), "cut", 22, RED)
        else:
            label(d, (cx + 95, cy + 85), "notch", 22, RED)
    # fallen tree: log lying toward the notch side, stump left
    cx = 900
    d.ellipse([cx - 50, cy - 50, cx + 50, cy + 50], fill=WOOD, outline=INK, width=4)
    d.rounded_rectangle([cx + 40, cy - 34, cx + 230, cy + 34], 30, fill=BARK, outline=INK, width=4)
    for k in range(6):
        x = cx + 70 + k * 28
        d.line([(x, cy - 30), (x + 8, cy + 30)], fill=(90, 68, 46), width=2)
    label(d, (cx, cy + 75), "stump", 20, SOFT)
    label(d, (cx + 140, cy - 55), "log", 20, SOFT)
    return im


# --- smokehouse: cross-section ------------------------------------------------
def smokehouse():
    im, d = paper(2)
    label(d, (W // 2, 40), "A smokehouse (side view)", 34, bold=True)
    gy = 430
    d.rectangle([20, gy, W - 20, H - 20], fill=DIRT)
    d.line([(20, gy), (W - 20, gy)], fill=INK, width=4)
    # room walls and roof
    x0, x1, top = 360, 900, 170
    d.rectangle([x0, top, x0 + 30, gy], fill=BARK, outline=INK, width=3)
    d.rectangle([x1 - 30, top, x1, gy], fill=BARK, outline=INK, width=3)
    d.polygon([(x0 - 30, top), ((x0 + x1) // 2, 90), (x1 + 30, top)], fill=(170, 150, 96), outline=INK)
    d.rectangle([x0, top - 6, x1, top + 4], fill=WOOD, outline=INK)
    # firebox on the left, joined by one opening
    fx0, fx1, ftop = 150, x0, 330
    d.rectangle([fx0, ftop, fx0 + 25, gy], fill=STONE, outline=INK, width=3)
    d.rectangle([fx0, ftop - 20, fx1, ftop], fill=STONE, outline=INK, width=3)
    # opening: gap at the bottom of the left wall
    d.rectangle([x0, gy - 60, x0 + 30, gy], fill=PAPER, outline=INK, width=2)
    # fire
    fx = 255
    for k, c in enumerate([(200, 80, 30), (230, 140, 40), (240, 200, 90)]):
        s = 36 - k * 10
        d.polygon([(fx - s, gy - 4), (fx, gy - 70 + k * 15), (fx + s, gy - 4)], fill=c)
    d.line([(fx - 40, gy - 4), (fx + 40, gy - 4)], fill=INK, width=6)
    label(d, (fx, ftop - 50), "firebox", 24, bold=True)
    label(d, (fx, ftop - 24 - 52), "", 20)
    # smoke path
    pts = [(fx + 30, gy - 60), (x0 + 15, gy - 30), (480, 330), (620, 240), (760, 230), (x1 - 15, 200), (x1 + 60, 150)]
    for i in range(len(pts) - 1):
        d.line([pts[i], pts[i + 1]], fill=(140, 140, 136), width=7)
    arrow(d, pts[-2], pts[-1], (110, 110, 106), 7)
    label(d, (x0 + 15, gy + 35), "one 1-block opening", 20, PAPER)
    # chimney on the far side
    d.rectangle([x1, 120, x1 + 60, gy], fill=STONE, outline=INK, width=3)
    label(d, (x1 + 150, 200), "chimney", 24, bold=True, anchor="mm")
    label(d, (x1 + 150, 228), "far side", 20, SOFT)
    # beam with hung cords and fish, a rack
    d.rectangle([x0 + 30, 210, x1 - 30, 222], fill=WOOD, outline=INK)
    for k in range(5):
        x = 450 + k * 85
        d.line([(x, 222), (x, 280)], fill=INK, width=2)
        d.ellipse([x - 10, 280, x + 10, 330], fill=(176, 120, 90), outline=INK, width=2)
    label(d, (630, 360), "food on cords and racks", 22, INK)
    label(d, (630, 388), "4 to 12 blocks across", 20, SOFT)
    return im


# --- shelter classes: five small cross-sections --------------------------------
def shelters():
    im, d = paper(3)
    label(d, (W // 2, 40), "How sheltered you are", 34, bold=True)
    names = ["Open air", "Covered", "Partial", "Shelter", "Solid shelter"]
    subs = ["no roof", "a roof", "roof + 3 walls", "closed room", "well insulated"]
    gy = 360
    for i, n in enumerate(names):
        cx = 130 + i * 235
        d.rectangle([cx - 105, gy, cx + 105, gy + 30], fill=DIRT, outline=INK, width=2)
        # person
        d.ellipse([cx - 12, gy - 92, cx + 12, gy - 68], fill=INK)
        d.line([(cx, gy - 68), (cx, gy - 30)], fill=INK, width=6)
        d.line([(cx, gy - 30), (cx - 14, gy)], fill=INK, width=5)
        d.line([(cx, gy - 30), (cx + 14, gy)], fill=INK, width=5)
        wall = BARK if i < 4 else (110, 120, 70)
        wt = 14 if i < 4 else 26
        if i >= 1:
            d.polygon([(cx - 95, gy - 150), (cx, gy - 205), (cx + 95, gy - 150)], fill=(170, 150, 96), outline=INK)
            if i == 1:
                for x in (cx - 80, cx + 66):
                    d.rectangle([x, gy - 150, x + 14, gy], fill=WOOD, outline=INK)
        if i >= 2:
            d.rectangle([cx - 95, gy - 150, cx - 95 + wt, gy], fill=wall, outline=INK, width=2)
        if i >= 3:
            d.rectangle([cx + 95 - wt, gy - 150, cx + 95, gy], fill=wall, outline=INK, width=2)
        if i == 2:
            d.rectangle([cx + 81, gy - 150, cx + 95, gy - 110], fill=wall, outline=INK, width=2)
            label(d, (cx + 70, gy - 60), "open", 18, RED)
        # warmth marks
        for k in range(i):
            label(d, (cx - 40 + k * 20, gy - 240 if i else gy - 120), "+", 30, RED, bold=True)
        label(d, (cx, gy + 70), n, 25, bold=True)
        label(d, (cx, gy + 100), subs[i], 19, SOFT)
    return im


# --- hide work: flow ------------------------------------------------------------
def hides():
    im, d = paper(4)
    label(d, (W // 2, 40), "From pelt to fur, leather or rawhide", 34, bold=True)

    def hide(cx, cy, col, hair=False):
        pts = [(cx - 70, cy - 40), (cx - 40, cy - 60), (cx, cy - 50), (cx + 40, cy - 60), (cx + 70, cy - 40), (cx + 60, cy + 10),
               (cx + 75, cy + 50), (cx + 30, cy + 45), (cx, cy + 60), (cx - 30, cy + 45), (cx - 75, cy + 50), (cx - 60, cy + 10)]
        d.polygon(pts, fill=col, outline=INK)
        if hair:
            rnd = random.Random(cx)
            for _ in range(60):
                x = cx + rnd.randint(-55, 55)
                y = cy + rnd.randint(-40, 40)
                d.line([(x, y), (x + 4, y + 8)], fill=(90, 66, 44), width=2)

    hide(140, 260, (150, 108, 74), True)
    label(d, (140, 350), "fresh pelt", 22, bold=True)
    label(d, (140, 376), "skinned off a carcass", 18, SOFT)
    arrow(d, (225, 260), (320, 260))
    label(d, (272, 235), "scraper", 18, SOFT)
    hide(400, 260, (196, 160, 120), True)
    label(d, (400, 350), "scraped", 22, bold=True)
    # branches
    arrow(d, (480, 230), (640, 140))
    arrow(d, (480, 260), (640, 260))
    arrow(d, (480, 290), (640, 390))
    label(d, (540, 150), "drying rack", 18, SOFT, anchor="rm")
    label(d, (560, 245), "brains, then smoke", 18, SOFT)
    label(d, (600, 410), "dehair, brains, smoke", 18, SOFT, anchor="rm")
    hide(730, 130, (214, 196, 150))
    label(d, (870, 130), "rawhide", 24, bold=True, anchor="lm")
    label(d, (870, 158), "thong, boiling bag, liners", 18, SOFT, anchor="lm")
    hide(730, 260, (160, 120, 82), True)
    label(d, (870, 260), "tanned fur", 24, bold=True, anchor="lm")
    label(d, (870, 288), "cloak, mitts, hat, wraps", 18, SOFT, anchor="lm")
    hide(730, 390, (138, 100, 66))
    label(d, (870, 390), "leather", 24, bold=True, anchor="lm")
    label(d, (870, 418), "tunic, leggings, moccasins", 18, SOFT, anchor="lm")
    return im


import guide_art2  # noqa: E402  (more pictures; drawn with the helpers above)
MORE = guide_art2.pictures(sys.modules[__name__])
import guide_art3  # noqa: E402  (healing plants, carrying water)
MORE.update(guide_art3.pictures(sys.modules[__name__]))
import guide_art4  # noqa: E402  (mining and crushing)
MORE.update(guide_art4.pictures(sys.modules[__name__]))
import guide_art5  # noqa: E402  (cold-hammering copper, smelting and casting)
MORE.update(guide_art5.pictures(sys.modules[__name__]))
import guide_art6  # noqa: E402  (caves)
MORE.update(guide_art6.pictures(sys.modules[__name__]))
import guide_art7  # noqa: E402  (the deadfall)
MORE.update(guide_art7.pictures(sys.modules[__name__]))
import guide_art8  # noqa: E402  (the knapping stones)
MORE.update(guide_art8.pictures(sys.modules[__name__]))
import guide_art9  # noqa: E402  (how a trail wears in)
MORE.update(guide_art9.pictures(sys.modules[__name__]))
import guide_art10  # noqa: E402  (antler working: groove and splinter)
MORE.update(guide_art10.pictures(sys.modules[__name__]))
import guide_art11  # noqa: E402  (the sickle: made, and a sweep of stands)
MORE.update(guide_art11.pictures(sys.modules[__name__]))
import guide_art12  # noqa: E402  (finding, first shelters, kiln, rope works, bees, juicing)
MORE.update(guide_art12.pictures(sys.modules[__name__]))
import guide_art13  # noqa: E402  (weather, snow and ice, fishing, fire keeping, power, storage)
MORE.update(guide_art13.pictures(sys.modules[__name__]))
import guide_art14  # noqa: E402  (the marks on an inventory slot)
MORE.update(guide_art14.pictures(sys.modules[__name__]))

ALL = {"felling": felling, "smokehouse": smokehouse, "shelter_classes": shelters, "hide_work": hides}
ALL.update(MORE)

if __name__ == "__main__":
    # guide_art.py OUT [NAME ...]: draws every picture, or only the names given.
    out = sys.argv[1]
    only = sys.argv[2:]
    os.makedirs(out, exist_ok=True)
    ims = []
    for name, fn in ALL.items():
        if only and name not in only:
            continue
        im = fn()
        im.save(os.path.join(out, name + ".png"))
        ims.append(im)
    sheet = Image.new("RGB", (W, H * len(ims) + 20 * (len(ims) - 1)), (40, 36, 30))
    for i, im in enumerate(ims):
        sheet.paste(im, (0, i * (H + 20)))
    sheet.save(os.path.join(out, "_sheet.png"))
    print("ok")
