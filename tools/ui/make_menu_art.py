"""Draws the menus' own art into assets/ui/menu/: the dark icon medallions and
the leather theme's small controls (switch, tick box, slider knob, arrows).

    python3 tools/ui/make_menu_art.py

A medallion is the item slot's dark inset (assets/ui/slot_normal.png) with a
glyph on it. Everything else is drawn here from shapes, at four times the size
and scaled down.
Medallions are 64 px (the menus show them at 24 to 44); controls are drawn at
the size the game shows them, since a CheckButton or slider never scales them.
"""

import math
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "ui", "menu")
S = 4  # supersample

LEATHER = (30, 26, 20, 255)
LEATHER_LIT = (48, 41, 31, 255)
BRASS_DARK = (74, 55, 27, 255)
BRASS = (150, 115, 58, 255)
BRASS_LIT = (214, 176, 102, 255)
GOLD = (231, 188, 99, 255)
CREAM = (240, 228, 205, 255)


def canvas(w, h):
    img = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def save(img, name):
    w, h = img.size
    img.resize((w // S, h // S), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))


def pts(*p):
    return [(x * S, y * S) for x, y in p]


def box(x0, y0, x1, y1):
    return [x0 * S, y0 * S, x1 * S - 1, y1 * S - 1]


def circle(d, cx, cy, r, **kw):
    d.ellipse(box(cx - r, cy - r, cx + r, cy + r), **kw)


def medallion():
    """The dark inset square an item sits in (ItemSlot's slot_normal art), the
    same one the tech tree puts its icons on, four times up to draw on."""
    slot = Image.open(os.path.join(OUT, "..", "slot_normal.png")).convert("RGBA")
    img = slot.resize((64 * S, 64 * S), Image.BICUBIC)
    return img, ImageDraw.Draw(img)


# --- glyphs, on the 64 px medallion, inside about 14..50 ------------------------

def g_resume(d):
    d.polygon(pts((25, 19), (46, 32), (25, 45)), fill=GOLD)


def g_new(d):  # a sprout
    d.line(pts((32, 46), (32, 28)), fill=GOLD, width=3 * S)
    d.chord(box(17, 18, 35, 36), 30, 210, fill=GOLD)
    d.chord(box(29, 13, 49, 33), -30, 150, fill=CREAM)
    d.line(pts((23, 46), (41, 46)), fill=GOLD, width=3 * S)


def g_load(d):  # an open book
    d.polygon(pts((17, 21), (30, 24), (30, 45), (17, 42)), fill=GOLD)
    d.polygon(pts((47, 21), (34, 24), (34, 45), (47, 42)), fill=GOLD)
    for y in (28, 33, 38):
        d.line(pts((20, y - 1), (27, y + 0.5)), fill=BRASS_DARK, width=S)
        d.line(pts((44, y - 1), (37, y + 0.5)), fill=BRASS_DARK, width=S)


def g_coop(d):  # two people
    circle(d, 38, 25, 6, fill=GOLD)
    d.pieslice(box(28, 32, 49, 56), 180, 360, fill=GOLD)
    circle(d, 26, 27, 7.5, fill=LEATHER)
    d.pieslice(box(13, 33, 40, 62), 180, 360, fill=LEATHER)
    circle(d, 26, 27, 6, fill=CREAM)
    d.pieslice(box(15, 35, 37, 58), 180, 360, fill=CREAM)


def g_options(d):  # a cog
    for i in range(8):
        a = math.tau * i / 8
        p = []
        for da, r in ((-0.24, 10), (-0.15, 16), (0.15, 16), (0.24, 10)):
            p.append((32 + r * math.cos(a + da), 32 + r * math.sin(a + da)))
        d.polygon(pts(*p), fill=GOLD)
    circle(d, 32, 32, 11.5, fill=GOLD)
    circle(d, 32, 32, 5, fill=LEATHER)


def g_bug(d):  # a beetle
    for y0, y1 in ((27, 22), (34, 34), (40, 46)):
        d.line(pts((24, y0), (16, y1)), fill=GOLD, width=2 * S)
        d.line(pts((40, y0), (48, y1)), fill=GOLD, width=2 * S)
    d.line(pts((28, 21), (24, 15)), fill=GOLD, width=2 * S)
    d.line(pts((36, 21), (40, 15)), fill=GOLD, width=2 * S)
    circle(d, 32, 23, 6, fill=GOLD)
    d.ellipse(box(22, 25, 42, 49), fill=GOLD)
    d.line(pts((32, 28), (32, 48)), fill=LEATHER, width=2 * S)


def g_update(d):  # down into a tray
    d.line(pts((32, 17), (32, 34)), fill=GOLD, width=5 * S)
    d.polygon(pts((22, 30), (42, 30), (32, 41)), fill=GOLD)
    d.line(pts((19, 38), (19, 46), (45, 46), (45, 38)), fill=CREAM, width=3 * S, joint="curve")


def g_quit(d):  # a doorway and the way out
    d.line(pts((34, 18), (20, 18), (20, 46), (34, 46)), fill=GOLD, width=3 * S, joint="curve")
    d.line(pts((27, 32), (42, 32)), fill=CREAM, width=4 * S)
    d.polygon(pts((39, 24), (49, 32), (39, 40)), fill=CREAM)


def g_save(d):  # a bookmark
    d.polygon(pts((23, 17), (41, 17), (41, 47), (32, 39), (23, 47)), fill=GOLD)
    d.line(pts((27, 22), (37, 22)), fill=BRASS_DARK, width=2 * S)


def g_reload(d):  # round again
    d.arc(box(19, 19, 45, 45), -35, 270, fill=GOLD, width=4 * S)
    d.polygon(pts((30, 13), (30, 29), (41, 21)), fill=GOLD)


def g_home(d):
    d.polygon(pts((15, 32), (32, 17), (49, 32)), fill=GOLD)
    d.rectangle(box(21, 31, 43, 47), fill=GOLD)
    d.rectangle(box(28, 36, 36, 47), fill=LEATHER)


def g_death(d):  # a skull
    circle(d, 32, 29, 13, fill=CREAM)
    d.rectangle(box(25, 36, 39, 46), fill=CREAM)
    circle(d, 27, 30, 4, fill=LEATHER)
    circle(d, 37, 30, 4, fill=LEATHER)
    d.polygon(pts((32, 34), (29.5, 39), (34.5, 39)), fill=LEATHER)
    for x in (29, 32, 35):
        d.line(pts((x, 42), (x, 46)), fill=LEATHER, width=S)


GLYPHS = {
    "resume": g_resume, "new": g_new, "load": g_load, "coop": g_coop, "options": g_options,
    "bug": g_bug, "update": g_update, "quit": g_quit, "save": g_save, "reload": g_reload,
    "home": g_home, "death": g_death,
}


# --- controls -------------------------------------------------------------------

def switch(on, dim):
    img, d = canvas(40, 22)
    d.rounded_rectangle(box(0, 0, 40, 22), radius=11 * S, fill=BRASS_DARK)
    d.rounded_rectangle(box(1, 1, 39, 21), radius=10 * S, fill=BRASS if on else (96, 82, 58, 255))
    d.rounded_rectangle(box(2.5, 2.5, 37.5, 19.5), radius=8.5 * S, fill=(176, 134, 62, 255) if on else LEATHER)
    x = 29 if on else 11
    circle(d, x, 11, 8, fill=BRASS_DARK)
    circle(d, x, 11, 7, fill=CREAM if on else (150, 138, 116, 255))
    return faded(img) if dim else img


def tick_box(on, dim):
    img, d = canvas(20, 20)
    d.rounded_rectangle(box(0, 0, 20, 20), radius=4 * S, fill=BRASS_DARK)
    d.rounded_rectangle(box(1, 1, 19, 19), radius=3 * S, fill=BRASS)
    d.rounded_rectangle(box(2.5, 2.5, 17.5, 17.5), radius=2 * S, fill=LEATHER)
    if on:
        d.line(pts((5, 10.5), (8.5, 14), (15, 6)), fill=GOLD, width=3 * S, joint="curve")
    return faded(img) if dim else img


def knob(fill):
    img, d = canvas(16, 16)  # no taller than the engine's, so menus keep their height
    circle(d, 8, 8, 7.6, fill=BRASS_DARK)
    circle(d, 8, 8, 6.4, fill=BRASS)
    circle(d, 8, 8, 4.1, fill=fill)
    return img


def chevron(w, h, points):
    img, d = canvas(w, h)
    d.line(pts(*points), fill=GOLD, width=2 * S, joint="curve")
    return img


def faded(img):
    r, g, b, a = img.split()
    return Image.merge("RGBA", (r, g, b, a.point(lambda v: v * 45 // 100)))


def sheet():
    """A parchment page set in the field guide's leather binding, as one
    nine-patch, for menus worn as parchment."""
    ui = os.path.join(OUT, "..")
    cover = Image.open(os.path.join(ui, "guide_frame.png")).convert("RGBA")
    page = Image.open(os.path.join(ui, "guide_page.png")).convert("RGBA")
    cover.alpha_composite(page, ((cover.width - page.width) // 2, (cover.height - page.height) // 2))
    cover.save(os.path.join(OUT, "sheet.png"))


def ink_arrows():
    """The field guide list's open and closed arrows, in ink: the engine's pale
    ones all but vanish on the dreary page."""
    a = Image.open(os.path.join(OUT, "..", "icons", "chevron.png")).convert("RGBA")
    a = a.getchannel("A").crop(a.getbbox()).resize((8, 11), Image.LANCZOS)
    closed = Image.new("L", (12, 12), 0)
    closed.paste(a, (2, 0))
    for name, alpha in (("ink_arrow", closed), ("ink_arrow_open", closed.rotate(-90))):
        out = Image.new("RGBA", (12, 12), (71, 56, 41, 0))   # UiStyle.INK_DIM
        out.putalpha(alpha)
        out.save(os.path.join(OUT, name + ".png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    sheet()
    ink_arrows()
    for name, glyph in GLYPHS.items():
        img, d = medallion()
        glyph(d)
        save(img, name)
    for on in (True, False):
        for dim in (False, True):
            tail = ("_on" if on else "_off") + ("_dim" if dim else "")
            save(switch(on, dim), "switch" + tail)
            save(tick_box(on, dim), "tick" + tail)
    save(knob(CREAM), "knob")
    save(knob((255, 250, 235, 255)), "knob_hover")
    save(faded(knob(CREAM)), "knob_dim")
    save(chevron(12, 12, ((2, 4), (6, 8), (10, 4))), "arrow")
    save(chevron(12, 8, ((2, 6), (6, 2), (10, 6))), "up")
    save(chevron(12, 8, ((2, 2), (6, 6), (10, 2))), "down")


if __name__ == "__main__":
    main()
