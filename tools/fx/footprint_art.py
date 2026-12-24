"""Footprint and animal track decals (FootprintViews; Block, questions 78 and 2214).

Draws the 4 by 4 atlas of prints, 64 px a cell, row by row in the order of
`FootprintViews.PRINTS`. Each cell is one stride seen from above, walking
down the picture (+Z in the game): a left and a right print, or a hare's four.
Blocky like the rest of the art: hard pixels, two tones. Dark is the pressed
bottom, light the rim pushed up round it; the shader colours them by the
ground (snow, mud, sand) and `size_m` in data/animals.json sizes the cell.
The shapes follow the real tracks: cloven hooves for deer, goats and sheep,
broad round halves for cattle,
dew claws behind a boar's, four toes for a wolf or fox, five for a bear,
badger or beaver, three spread toes for a grouse, webs for ducks and geese,
and a hare's long hind feet landing ahead of its forefeet.
A shod player leaves the outline of the shoe, with no toes (asked for by Kyle,
2026-12-23): a moccasin's smooth sole, a fur wrap's broad blob crossed by its
two bindings, a fibre wrap's sole criss-crossed by the twisted grass.

    python3 tools/fx/footprint_art.py [out.png]
"""
import sys
from PIL import Image, ImageDraw

C = 64
NAMES = ["foot", "hoof", "boar", "paw", "bear", "badger", "hare", "bird", "web", "beaver", "ox", "moccasin", "fur_wrap", "fibre_wrap"]


def oval(d, x, y, rx, ry):
    d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=255)


# Each print is drawn round (x, y), its toes toward +y; m mirrors left and right.
def foot(d, x, y, m):
    oval(d, x, y - 7, 4, 4)
    oval(d, x + m, y, 3, 7)
    oval(d, x, y + 6, 5, 5)
    for i, (dx, dy) in enumerate([(-4, 12), (-1, 13), (2, 12), (5, 10)]):
        oval(d, x + dx * -m, y + dy, 1.6 if i == 0 else 1, 1.6 if i == 0 else 1)


def moccasin(d, x, y, m):
    oval(d, x, y - 8, 5, 5)
    oval(d, x + m, y - 1, 3, 7)
    oval(d, x, y + 6, 6, 8)


def fur_wrap(d, x, y, m):
    oval(d, x, y - 5, 7, 8)
    oval(d, x, y + 5, 8, 9)
    for dy in (-5, 4):
        d.line([(x - 9, y + dy - m), (x + 9, y + dy + m)], fill=0, width=2)


def fibre_wrap(d, x, y, m):
    oval(d, x, y - 5, 5, 8)
    oval(d, x, y + 5, 6, 8)
    for dy in (-12, -4, 4):
        d.line([(x - 7, y + dy), (x + 7, y + dy + 8)], fill=0, width=1)
        d.line([(x + 7, y + dy), (x - 7, y + dy + 8)], fill=0, width=1)


def hoof(d, x, y, m, dew=False):
    for s in (-1, 1):
        d.polygon([(x + s, y - 6), (x + s * 5, y - 5), (x + s * 5, y + 1), (x + s * 2, y + 8), (x + s, y + 6)], fill=255)
        if dew:
            oval(d, x + s * 6, y - 11, 1.5, 2)


def ox(d, x, y, m):
    for s in (-1, 1):
        oval(d, x + s * 5, y - 2, 4, 7)
        oval(d, x + s * 4, y + 4, 3, 5)


def paw(d, x, y, m, toes=4, claws=False, pad=5):
    oval(d, x, y - 3, pad, pad * 0.75)
    span = pad * 1.35
    for i in range(toes):
        t = -1 + 2 * i / (toes - 1)
        tx, ty = x + t * span, y + pad * 1.05 - abs(t) ** 2 * pad * 0.75
        oval(d, tx, ty, pad * 0.33, pad * 0.45)
        if claws:
            d.line([(tx, ty + pad * 0.6), (tx + t, ty + pad * 1.0)], fill=255, width=1)


def bird(d, x, y, m, web=False):
    tips = [(x - 8, y + 6), (x, y + 10), (x + 8, y + 6)]
    if web:
        d.polygon([(x, y - 5), tips[0], (x - 4, y + 5), tips[1], (x + 4, y + 5), tips[2]], fill=255)
    for t in tips:
        d.line([(x, y - 5), t], fill=255, width=2)
    d.line([(x, y - 5), (x, y - 9)], fill=255, width=2)


def beaver(d, x, y, m):
    bird(d, x, y, m, True)
    oval(d, x, y - 6, 4, 4)


def cell(name):
    im = Image.new("L", (C, C), 0)
    d = ImageDraw.Draw(im)
    if name == "hare":
        for x in (21, 43):
            oval(d, x, 46, 4, 10)
        oval(d, 30, 20, 3, 5)
        oval(d, 35, 8, 3, 5)
        return im
    draw = {
        "foot": foot, "hoof": hoof, "ox": ox,
        "moccasin": moccasin, "fur_wrap": fur_wrap, "fibre_wrap": fibre_wrap, "beaver": beaver, "bird": bird,
        "boar": lambda *a: hoof(*a, dew=True),
        "paw": lambda *a: paw(*a, claws=True, pad=6),
        "bear": lambda *a: paw(*a, toes=5, claws=True, pad=9),
        "badger": lambda *a: paw(*a, toes=5, claws=True, pad=6),
        "web": lambda *a: bird(*a, web=True),
    }[name]
    draw(d, 19, 16, 1)
    draw(d, 45, 46, -1)
    return im


def main():
    out = Image.new("RGBA", (C * 4, C * 4), (0, 0, 0, 0))
    for i, name in enumerate(NAMES):
        im = cell(name).point(lambda v: 255 if v > 127 else 0)
        px = im.load()
        ox, oy = (i % 4) * C, (i // 4) * C
        for y in range(C):
            for x in range(C):
                if px[x, y]:
                    out.putpixel((ox + x, oy + y), (0, 0, 0, 255))
                elif any(0 <= x + dx < C and 0 <= y + dy < C and px[x + dx, y + dy] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    out.putpixel((ox + x, oy + y), (255, 255, 255, 255))
    out.save(sys.argv[1] if len(sys.argv) > 1 else "assets/textures/fx/footprints_4x4.png")


main()
