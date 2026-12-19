#!/usr/bin/env python3
"""Draws the start screen's title logo, assets/ui/title_logo.png.

"Stone" in carved, cracked stone, a small "and" between two rules, and
"Embers" in glowing molten orange, after Block's mockup (2026-12-19).
Set in the game's heading font (Merriweather Bold). Same seed, same picture.

    python3 tools/ui/make_title_logo.py            # writes assets/ui/title_logo.png
    python3 tools/ui/make_title_logo.py OUT.png

Needs Pillow and numpy.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT = os.path.join(ROOT, "assets", "fonts", "Merriweather_700Bold.ttf")
OUT = os.path.join(ROOT, "assets", "ui", "title_logo.png")
SS = 2                    # drawn at twice the size, then scaled down
W, H = 1160 * SS, 560 * SS
SEED = 751                # the question that asked for the title art


def noise(rng, w, h, cell):
    """Smooth value noise in 0..1, one octave."""
    small = rng.random((max(2, h // cell + 2), max(2, w // cell + 2))).astype(np.float32)
    im = Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    return np.asarray(im, dtype=np.float32) / 255.0


def fbm(rng, w, h, cell, octaves=4):
    total = np.zeros((h, w), np.float32)
    amp, norm = 1.0, 0.0
    for _ in range(octaves):
        total += noise(rng, w, h, max(2, cell)) * amp
        norm += amp
        amp *= 0.5
        cell //= 2
    return total / norm


def text_mask(text, size, cx, top, tracking=0):
    """An L mask of `text` centred on cx with its ink starting at `top`. Returns (mask, ink box)."""
    font = ImageFont.truetype(FONT, size)
    widths = [font.getlength(ch) for ch in text]
    total = sum(widths) + tracking * (len(text) - 1)
    box = font.getbbox(text)
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    x = cx - total / 2.0
    for ch, wd in zip(text, widths):
        d.text((x, top - box[1]), ch, font=font, fill=255)
        x += wd + tracking
    return mask, mask.getbbox()


def bevel(mask, radius, light=(-0.6, -0.8)):
    """Light on a raised shape: positive on the edges facing the light (top left)."""
    hgt = np.asarray(mask.filter(ImageFilter.GaussianBlur(radius)), dtype=np.float32) / 255.0
    gy, gx = np.gradient(hgt)
    lit = -(gx * light[0] + gy * light[1])
    return lit * radius


def to_layer(rgb, mask):
    out = np.dstack([np.clip(rgb, 0, 255), np.asarray(mask, dtype=np.float32)])
    return Image.fromarray(out.astype(np.uint8), "RGBA")


def flat(colour, mask, alpha=1.0):
    a = np.asarray(mask, dtype=np.float32) * alpha
    rgb = np.empty((H, W, 3), np.float32)
    rgb[:] = colour
    return Image.fromarray(np.dstack([rgb, a]).astype(np.uint8), "RGBA")


def grow(mask, px):
    return mask.filter(ImageFilter.MaxFilter(px * 2 + 1))


def cracks(rng, box, count):
    """Thin wandering cracks across a box: (dark lines, their lit lower lips)."""
    dark = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(dark)
    x0, y0, x1, y1 = box
    for _ in range(count):
        x = rng.uniform(x0, x1)
        y = rng.uniform(y0, y1)
        ang = rng.uniform(0, np.pi)
        pts = [(x, y)]
        for _ in range(int(rng.integers(5, 14))):
            ang += rng.normal(0, 0.55)
            step = rng.uniform(8, 22) * SS
            x += np.cos(ang) * step
            y += np.sin(ang) * step
            pts.append((x, y))
        d.line(pts, fill=255, width=int(rng.integers(1, 3)) * SS, joint="curve")
        if rng.random() < 0.6:   # a short branch
            k = int(rng.integers(1, len(pts) - 1))
            bx, by = pts[k]
            bang = ang + rng.choice([-1.0, 1.0]) * rng.uniform(0.6, 1.2)
            d.line([(bx, by), (bx + np.cos(bang) * 30 * SS, by + np.sin(bang) * 30 * SS)], fill=255, width=SS)
    lip = ImageChops.offset(dark, SS, SS)
    return dark, lip


def stone_layer(rng, mask):
    box = mask.getbbox()
    grain = fbm(rng, W, H, 96 * SS, 5)
    fine = fbm(rng, W, H, 8 * SS, 2)
    rows = np.linspace(0.0, 1.0, box[3] - box[1], dtype=np.float32)
    shade = np.zeros((H, 1), np.float32)
    shade[box[1]:box[3], 0] = 1.0 - rows          # lighter at the top
    v = 0.60 + (grain - 0.5) * 0.42 + (fine - 0.5) * 0.16 + (shade - 0.5) * 0.26
    rgb = np.dstack([v * 214, v * 200, v * 180])  # warm grey
    lit = bevel(mask, 5 * SS)
    rgb += np.clip(lit, 0, None)[..., None] * np.array([150, 142, 126], np.float32)
    rgb += np.clip(lit, None, 0)[..., None] * np.array([150, 150, 150], np.float32)
    dark, lip = cracks(rng, box, 26)
    dk = np.asarray(dark.filter(ImageFilter.GaussianBlur(0.6 * SS)), dtype=np.float32)[..., None] / 255.0
    lp = np.asarray(lip.filter(ImageFilter.GaussianBlur(0.6 * SS)), dtype=np.float32)[..., None] / 255.0
    rgb = rgb + lp * 34.0
    rgb = rgb * (1.0 - dk * 0.78)
    return to_layer(rgb, mask)


def ember_layer(rng, mask):
    box = mask.getbbox()
    rows = np.zeros((H, 1), np.float32)
    rows[box[1]:box[3], 0] = np.linspace(0.0, 1.0, box[3] - box[1], dtype=np.float32)
    rows[box[3]:, 0] = 1.0
    stops = np.array([0.0, 0.35, 0.7, 1.0], np.float32)
    cols = np.array([[255, 226, 120], [252, 158, 38], [226, 84, 14], [150, 34, 8]], np.float32)
    rgb = np.dstack([np.interp(rows, stops, cols[:, c]) * np.ones((1, W), np.float32) for c in range(3)])
    # Cooling crust: darker patches, with bright seams where the noise crosses its middle.
    crust = fbm(rng, W, H, 40 * SS, 4)
    patch = np.clip((crust - 0.52) * 5.0, 0.0, 1.0)[..., None]
    seam = np.clip(1.0 - np.abs(crust - 0.50) * 26.0, 0.0, 1.0)[..., None]
    rgb = rgb * (1.0 - patch * 0.42)
    rgb += seam * np.array([70, 52, 10], np.float32)
    lit = bevel(mask, 5 * SS)
    rgb += np.clip(lit, 0, None)[..., None] * np.array([120, 120, 80], np.float32)
    rgb += np.clip(lit, None, 0)[..., None] * np.array([190, 120, 40], np.float32)
    return to_layer(rgb, mask)


def rule(d, x0, x1, y, thick):
    """A bar that swells toward the middle of its length and comes to a point at each end."""
    n = 24
    top = []
    for k in range(n + 1):
        f = k / n
        top.append((x0 + (x1 - x0) * f, y - thick * (1.0 - abs(2.0 * f - 1.0) ** 2.2)))
    d.polygon(top + [(x, 2 * y - yy) for x, yy in reversed(top)], fill=255)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    rng = np.random.default_rng(SEED)
    cx = W // 2
    stone, sbox = text_mask("Stone", 190 * SS, cx, 34 * SS, tracking=-2 * SS)
    embers, ebox = text_mask("Embers", 214 * SS, cx, sbox[3] + 62 * SS, tracking=-2 * SS)
    # The small "and" and its two rules sit between the words, as wide as "Embers".
    mid_y = (sbox[3] + ebox[1]) // 2 + 4 * SS
    and_mask, abox = text_mask("and", 58 * SS, cx, 0)
    and_mask = ImageChops.offset(and_mask, 0, mid_y - (abox[1] + abox[3]) // 2)
    abox = and_mask.getbbox()
    d = ImageDraw.Draw(and_mask)
    gap = 20 * SS
    rule(d, ebox[0] + 6 * SS, abox[0] - gap, mid_y + 2 * SS, 5 * SS)
    rule(d, abox[2] + gap, ebox[2] - 6 * SS, mid_y + 2 * SS, 5 * SS)
    stone_all = ImageChops.lighter(stone, and_mask)

    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # The embers' glow, behind everything, also catching the rules above them.
    for radius, colour, alpha in ((46 * SS, (255, 96, 16), 0.55), (16 * SS, (255, 132, 30), 0.85)):
        img.alpha_composite(flat(colour, grow(embers, 4 * SS).filter(ImageFilter.GaussianBlur(radius)), alpha))
    # A soft shadow under the stone, then dark outlines.
    shadow = ImageChops.offset(grow(stone_all, 3 * SS), 4 * SS, 7 * SS).filter(ImageFilter.GaussianBlur(7 * SS))
    img.alpha_composite(flat((0, 0, 0), shadow, 0.8))
    img.alpha_composite(flat((22, 17, 13), grow(stone_all, 3 * SS).filter(ImageFilter.GaussianBlur(0.8 * SS))))
    img.alpha_composite(flat((70, 16, 4), grow(embers, 3 * SS).filter(ImageFilter.GaussianBlur(0.8 * SS))))
    img.alpha_composite(stone_layer(rng, stone_all))
    img.alpha_composite(ember_layer(rng, embers))
    img = img.resize((W // SS, H // SS), Image.LANCZOS)
    box = img.getbbox()
    pad = 8
    img = img.crop((max(0, box[0] - pad), max(0, box[1] - pad), min(img.width, box[2] + pad), min(img.height, box[3] + pad)))
    img.save(out)
    print("wrote", out, img.size)


if __name__ == "__main__":
    main()
