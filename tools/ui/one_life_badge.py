"""Draw the HUD's "one life" badge icon (question 1392, Block): a small
isometric voxel picture in Block's blocky voxel style, 32 x 32 like the
other HUD icons in assets/ui/icons/.

    python3 tools/ui/one_life_badge.py OUT_DIR [--preview]

Writes OUT_DIR/one_life_<variant>.png for each variant; with --preview also
OUT_DIR/one_life_badge_preview.png, the variants on the HUD's clock panel
(leather, from assets/ui/) beside a mock clock and day bar, at 3x.
The chosen variant is copied to assets/ui/icons/one_life.png.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

A = 3   # half the width of a voxel's top diamond, in pixels
H = 3   # height of a voxel's side, in pixels


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (255,)


def draw_voxels(vox, size=32, origin=None, light=(1.0, 0.78, 0.6), a=None, h=None):
    """vox: {(x, y, z): (r, g, b) or ((r, g, b), glow)}; y is up.
    Faces: top, left (x side), right (z side), lit by `light`; a glowing
    voxel keeps its colour on every face."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    if origin is None:
        origin = (size // 2, size // 2)
    ox, oy = origin
    A_, H_ = (a or globals()['A']), (h or globals()['H'])
    for (x, y, z) in sorted(vox, key=lambda p: (p[0] + p[2], p[1], p[0])):
        v = vox[(x, y, z)]
        col, glow = (v, False) if len(v) == 3 and isinstance(v[0], int) else v
        A, H = A_, H_
        sx = ox + (x - z) * A
        sy = oy + (x + z) * A // 2 - y * H
        top = [(sx, sy), (sx + A, sy + A // 2), (sx, sy + A), (sx - A, sy + A // 2)]
        left = [(sx - A, sy + A // 2), (sx, sy + A), (sx, sy + A + H), (sx - A, sy + A // 2 + H)]
        right = [(sx, sy + A), (sx + A, sy + A // 2), (sx + A, sy + A // 2 + H), (sx, sy + A + H)]
        k = (1.0, 1.0, 1.0) if glow else light
        d.polygon(left, fill=shade(col, k[1]))
        d.polygon(right, fill=shade(col, k[2]))
        d.polygon(top, fill=shade(col, k[0]))
    return im


def outline(im, col=(28, 22, 18, 255)):
    """A one-pixel dark edge round the picture, like the HUD icons' soft edge."""
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    px = im.load()
    po = out.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                if 0 <= x + dx < w and 0 <= y + dy < h and px[x + dx, y + dy][3] > 0:
                    po[x, y] = col
                    break
    out.alpha_composite(im)
    return out


CRUST = (58, 44, 38)
ASH = (122, 112, 104)
RED = ((196, 58, 30), True)
ORANGE = ((236, 120, 36), True)
YELLOW = ((255, 204, 92), True)
STONE = (128, 122, 112)
STONE_D = (100, 95, 88)


def ember():
    """One glowing ember: a charcoal lump split by glowing cracks."""
    v = {}
    for x in range(3):
        for z in range(3):
            v[(x, 0, z)] = CRUST
    for x in range(3):
        for z in range(2):
            v[(x, 1, z)] = CRUST
    v[(1, 2, 0)] = CRUST
    v[(0, 2, 0)] = ASH
    # glowing cracks on the faces we see
    v[(2, 0, 1)] = RED
    v[(2, 1, 0)] = ORANGE
    v[(1, 0, 2)] = ORANGE
    v[(2, 0, 2)] = RED
    v[(1, 1, 1)] = YELLOW
    v[(0, 1, 1)] = RED
    return v


def ember_on_stone():
    """The ember lying on a flat stone (the game's name: stone and embers)."""
    v = {}
    for x in range(-1, 4):
        for z in range(-1, 4):
            if (x, z) in ((-1, -1), (3, 3), (-1, 3), (3, -1)):
                continue
            v[(x, -1, z)] = STONE if (x + z) % 3 else STONE_D
    v.update({(x, y, z): c for (x, y, z), c in ember().items() if y < 2})
    v[(1, 1, 1)] = YELLOW
    return v


HEART = [
    " XX XX ",
    "XhXXXXX",
    "XXXXXXX",
    " XXXXX ",
    "  XXX  ",
    "   X   ",
]


def heart():
    """One voxel heart, one deep: one life."""
    v = {}
    rows = len(HEART)
    for r, row in enumerate(HEART):
        for c, ch in enumerate(row):
            if ch == "X":
                col = (214, 70, 58)
                if r <= 1 and c in (1, 4):
                    col = (240, 128, 110)   # a highlight on each lobe
                v[(c, rows - 1 - r, 0)] = col
    return v


VARIANTS = {"ember": (ember, (16, 14)), "ember_stone": (ember_on_stone, (16, 14)), "heart": (heart, (9, 13))}


def front_voxels(mask, px=4, depth=2, col=(214, 70, 58), hi=(244, 136, 116)):
    """A pixel mask drawn as blocks seen from the front, each pushed back by
    `depth` pixels down and to the right in a darker shade (the voxel item
    icons' look)."""
    rows = len(mask)
    cols = max(len(r) for r in mask)
    im = Image.new("RGBA", (cols * px + depth, rows * px + depth), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for r, row in enumerate(mask):
        for c, ch in enumerate(row):
            if ch != " ":
                d.rectangle([c * px + depth, r * px + depth, c * px + depth + px - 1, r * px + depth + px - 1],
                    fill=shade(col, 0.55))
    for r, row in enumerate(mask):
        for c, ch in enumerate(row):
            if ch != " ":
                fill = hi if ch == "h" else col
                d.rectangle([c * px, r * px, c * px + px - 1, r * px + px - 1], fill=fill + (255,))
                d.line([c * px, r * px + px - 1, c * px + px - 1, r * px + px - 1], fill=shade(fill, 0.85))
    return im


def fit(im, size=32):
    """Crop to the picture and centre it in a size x size icon."""
    box = im.getbbox()
    im = im.crop(box)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return out


def icon(name):
    fn, _origin = VARIANTS[name]
    if name == "heart":
        return outline(fit(front_voxels(HEART, 4, 2), 32))
    return outline(fit(draw_voxels(fn(), 64, (32, 28)), 32))


def preview(out_dir, icons):
    root = os.path.join(os.path.dirname(__file__), "..", "..")
    panel = Image.open(os.path.join(root, "assets/ui/panel.png")).convert("RGBA")
    chip = Image.open(os.path.join(root, "assets/ui/chip.png")).convert("RGBA")
    head = ImageFont.truetype(os.path.join(root, "assets/fonts/Merriweather_700Bold.ttf"), 17)
    small = ImageFont.truetype(os.path.join(root, "assets/fonts/OpenSans-Regular.ttf"), 13)

    def nine(src, w, h, m):
        out = Image.new("RGBA", (w, h))
        sw, sh = src.size
        xs = [0, m, sw - m, sw]
        ys = [0, m, sh - m, sh]
        dx = [0, m, w - m, w]
        dy = [0, m, h - m, h]
        for i in range(3):
            for j in range(3):
                piece = src.crop((xs[i], ys[j], xs[i + 1], ys[j + 1]))
                piece = piece.resize((max(1, dx[i + 1] - dx[i]), max(1, dy[j + 1] - dy[j])), Image.NEAREST)
                out.paste(piece, (dx[i], dy[j]))
        return out

    tiles = []
    for name, ic in icons.items():
        t = Image.new("RGBA", (300, 96), (52, 60, 44, 255))
        p = nine(panel, 182, 84, 20)
        t.alpha_composite(p, (6, 6))
        d = ImageDraw.Draw(t)
        d.text((20, 16), "Day 3, 14:20", font=head, fill=(240, 228, 205))
        for i in range(48):
            h = 24.0 * (i + 0.5) / 48
            light = max(0.0, min(1.0, 1.0 - abs(h - 13.0) / 6.0))
            c = tuple(int(a + (b - a) * light) for a, b in zip((31, 36, 71), (242, 217, 128)))
            d.rectangle([20 + i * 150 / 48, 43, 20 + (i + 1) * 150 / 48, 47], fill=c)
        d.rectangle([20 + 150 * 14.33 / 24 - 1, 42, 20 + 150 * 14.33 / 24 + 1, 48], fill=(255, 255, 255))
        d.text((20, 54), "Air 8 \u00b0C   Outdoors", font=small, fill=(203, 189, 163))
        c = nine(chip, 100, 30, 9)
        t.alpha_composite(c, (194, 10))
        t.alpha_composite(ic.resize((22, 22), Image.NEAREST), (200, 14))
        d.text((225, 16), "One life", font=small, fill=(231, 188, 99))
        tiles.append((name, t))
    big = 8
    W = 3 * 300
    sheet = Image.new("RGBA", (W, 96 + 32 * big + 40), (40, 40, 40, 255))
    d = ImageDraw.Draw(sheet)
    for i, (name, t) in enumerate(tiles):
        sheet.alpha_composite(icons[name].resize((32 * big, 32 * big), Image.NEAREST), (i * 300 + 22, 4))
        d.text((i * 300 + 110, 32 * big + 8), "(%s) %s" % ("abc"[i], name), font=small, fill=(230, 230, 230))
    y = 32 * big + 34
    for i, (name, t) in enumerate(tiles):
        sheet.alpha_composite(t.resize((300 * 3 // 3, 96)), (i * 300, y))
    # the in-HUD look at 3x, one under another
    hud = Image.new("RGBA", (900, 96 * 3 * 3 // 3 * 1), (40, 40, 40, 255))
    rows = [t.resize((900, 288), Image.NEAREST) for _, t in tiles]
    full = Image.new("RGBA", (900, sheet.height + 288 * 3), (40, 40, 40, 255))
    full.alpha_composite(sheet, (0, 0))
    for i, r in enumerate(rows):
        full.alpha_composite(r, (0, sheet.height + 288 * i))
    full.save(os.path.join(out_dir, "one_life_badge_preview.png"))


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "."
    os.makedirs(out_dir, exist_ok=True)
    icons = {}
    for name in VARIANTS:
        icons[name] = icon(name)
        icons[name].save(os.path.join(out_dir, "one_life_%s.png" % name))
    if "--preview" in sys.argv:
        preview(out_dir, icons)


if __name__ == "__main__":
    main()
