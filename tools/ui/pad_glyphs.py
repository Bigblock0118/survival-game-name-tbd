"""Draw the gamepad button pictures for button prompts (PadInput stage 2).

Pixel art on a 16 x 16 grid, saved at 32 x 32 (each grid pixel 2 x 2) into
assets/ui/pad/<style>_<button>.png, styles "xbox" and "ps" (Block, question
83401: the pictures follow the pad). With --preview PATH it also writes a
sheet of every picture, larger, on the HUD's leather and the guide's parchment.

    python3 tools/ui/pad_glyphs.py [--out assets/ui/pad] [--preview sheet.png]
"""
import argparse
import os
from PIL import Image, ImageDraw

G = 16
SCALE = 2

# 3 x 5 pixel letters and digits for button labels.
FONT = {
    "A": ["010", "101", "111", "101", "101"],
    "B": ["110", "101", "110", "101", "110"],
    "X": ["101", "101", "010", "101", "101"],
    "Y": ["101", "101", "010", "010", "010"],
    "L": ["100", "100", "100", "100", "111"],
    "R": ["110", "101", "110", "101", "101"],
    "T": ["111", "010", "010", "010", "010"],
    "1": ["010", "110", "010", "010", "111"],
    "2": ["110", "001", "010", "100", "111"],
    "3": ["110", "001", "010", "001", "110"],
}

# 5 x 7 letters for the face buttons, easier to read than the small ones.
BIG = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
}

DARK = (34, 30, 28, 255)
RIM = (12, 10, 10, 255)
BODY = (70, 66, 64, 255)
LIGHT = (120, 114, 108, 255)
WHITE = (236, 230, 220, 255)
XBOX = {"a": (92, 168, 64), "b": (198, 62, 52), "x": (56, 112, 196), "y": (222, 178, 46)}
PS = {"a": (126, 160, 222), "b": (222, 96, 92), "x": (216, 128, 186), "y": (82, 184, 150)}


def canvas():
    return Image.new("RGBA", (G, G), (0, 0, 0, 0))


def disc(img, fill, r=7.2):
    px = img.load()
    for y in range(G):
        for x in range(G):
            d = ((x + 0.5 - 8) ** 2 + (y + 0.5 - 8) ** 2) ** 0.5
            if d <= r:
                px[x, y] = RIM
            if d <= r - 1.0:
                px[x, y] = fill
    # highlight top-left, shade bottom-right, one pixel each
    for y in range(G):
        for x in range(G):
            d = ((x + 0.5 - 8) ** 2 + (y + 0.5 - 8) ** 2) ** 0.5
            if r - 2.0 < d <= r - 1.0:
                c = px[x, y]
                k = 1.25 if x + y < 15 else 0.75
                px[x, y] = tuple(min(255, int(v * k)) for v in c[:3]) + (255,)


def text(img, s, x0, y0, col=WHITE):
    px = img.load()
    x = x0
    for ch in s:
        rows = FONT[ch]
        for j, row in enumerate(rows):
            for i, b in enumerate(row):
                if b == "1":
                    px[x + i, y0 + j] = col
        x += 4


def centred(img, s, y0=6, col=WHITE):
    w = len(s) * 4 - 1
    text(img, s, (G - w) // 2, y0, col)


def face_xbox(name):
    img = canvas()
    disc(img, DARK)
    col = XBOX[name] + (255,)
    px = img.load()
    for j, row in enumerate(BIG[name.upper()]):
        for i, b in enumerate(row):
            if b == "1":
                px[5 + i, 4 + j] = col
    return img


def face_ps(name):
    img = canvas()
    disc(img, DARK)
    col = PS[name] + (255,)
    d = ImageDraw.Draw(img)
    if name == "a":   # cross
        d.line([(5, 5), (10, 10)], fill=col)
        d.line([(10, 5), (5, 10)], fill=col)
        d.line([(5, 6), (9, 10)], fill=col)
        d.line([(10, 6), (6, 10)], fill=col)
    elif name == "b":   # circle
        d.ellipse([4, 4, 11, 11], outline=col, width=2)
    elif name == "x":   # square
        d.rectangle([5, 5, 10, 10], outline=col)
    else:   # triangle
        d.polygon([(8, 4), (12, 11), (3, 11)], outline=col)
    return img


def pill(label, tall=False):
    img = canvas()
    d = ImageDraw.Draw(img)
    top, bottom = (2, 13) if tall else (4, 11)
    d.rounded_rectangle([1, top, 14, bottom], radius=3 if tall else 3, fill=RIM)
    d.rounded_rectangle([2, top + 1, 13, bottom - 1], radius=2, fill=BODY)
    d.line([(3, top + 1), (12, top + 1)], fill=LIGHT)
    centred(img, label, (top + bottom) // 2 - 2)
    return img


def stick(label):
    img = canvas()
    disc(img, BODY)
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 12, 12], outline=RIM)
    centred(img, label, 6)
    return img


def dpad(arm):
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rectangle([5, 1, 10, 14], fill=RIM)
    d.rectangle([1, 5, 14, 10], fill=RIM)
    d.rectangle([6, 2, 9, 13], fill=BODY)
    d.rectangle([2, 6, 13, 9], fill=BODY)
    lit = {"up": [6, 2, 9, 5], "down": [6, 10, 9, 13], "left": [2, 6, 5, 9], "right": [10, 6, 13, 9]}.get(arm)
    if lit:
        d.rectangle(lit, fill=WHITE)
    return img


def small(kind):
    img = canvas()
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([2, 3, 13, 12], radius=3, fill=RIM)
    d.rounded_rectangle([3, 4, 12, 11], radius=2, fill=BODY)
    if kind == "view":   # two overlapping windows
        d.rectangle([4, 5, 8, 8], outline=WHITE)
        d.rectangle([7, 7, 11, 10], fill=BODY, outline=WHITE)
    elif kind == "menu":   # three lines
        for y in (6, 8, 10):
            d.line([(5, y), (10, y)], fill=WHITE)
    elif kind == "create":   # three short strokes up
        for x in (5, 7, 9):
            d.line([(x + 1, 6), (x, 9)], fill=WHITE)
    elif kind == "options":   # three lines, short
        for y in (6, 8, 10):
            d.line([(6, y), (9, y)], fill=WHITE)
    return img


def pictures():
    out = {}
    for b in ("a", "b", "x", "y"):
        out["xbox_" + b] = face_xbox(b)
        out["ps_" + b] = face_ps(b)
    for style, shoulder, trigger, l3, r3, back, start in (
            ("xbox", ("LB", "RB"), ("LT", "RT"), "L", "R", "view", "menu"),
            ("ps", ("L1", "R1"), ("L2", "R2"), "L3", "R3", "create", "options")):
        out[style + "_lb"] = pill(shoulder[0])
        out[style + "_rb"] = pill(shoulder[1])
        out[style + "_lt"] = pill(trigger[0], True)
        out[style + "_rt"] = pill(trigger[1], True)
        out[style + "_l3"] = stick(l3)
        out[style + "_r3"] = stick(r3)
        out[style + "_back"] = small(back)
        out[style + "_start"] = small(start)
        for arm in ("up", "down", "left", "right"):
            out["%s_dpad_%s" % (style, arm)] = dpad(arm)
        out[style + "_lstick"] = stick("L" if style == "xbox" else "L3")
        out[style + "_rstick"] = stick("R" if style == "xbox" else "R3")
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="assets/ui/pad")
    ap.add_argument("--preview")
    a = ap.parse_args()
    pics = pictures()
    os.makedirs(a.out, exist_ok=True)
    for name, img in pics.items():
        img.resize((G * SCALE, G * SCALE), Image.NEAREST).save(os.path.join(a.out, name + ".png"))
    if a.preview:
        order = ["a", "b", "x", "y", "lb", "rb", "lt", "rt", "l3", "r3", "back", "start",
                 "dpad_up", "dpad_down", "dpad_left", "dpad_right"]
        cell = 72
        sheet = Image.new("RGBA", (len(order) * cell + 16, 4 * cell + 16), (0, 0, 0, 255))
        bgs = [(92, 62, 40, 255), (226, 208, 170, 255)]   # leather HUD, parchment guide
        for row, (style, bg) in enumerate([("xbox", bgs[0]), ("ps", bgs[0]), ("xbox", bgs[1]), ("ps", bgs[1])]):
            ImageDraw.Draw(sheet).rectangle([0, 8 + row * cell, sheet.width, 8 + (row + 1) * cell - 1], fill=bg)
            for i, b in enumerate(order):
                img = pics["%s_%s" % (style, b)].resize((64, 64), Image.NEAREST)
                sheet.alpha_composite(img, (8 + i * cell + 4, 8 + row * cell + 4))
        sheet.save(a.preview)


if __name__ == "__main__":
    main()
