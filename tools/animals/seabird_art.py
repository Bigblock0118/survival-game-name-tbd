"""Coats for the island seabirds (Kyle, question 3510, 2026-12-23).

The mallard's coat (assets/textures/entities/surface_coat_duck.png, 64 px of
4-pixel feather cells) with its shading kept and its colours moved to each
seabird's: the eider hen's barred brown, the herring gull's white and the
puffin's black. The models in scripts/entities/animal_models.gd add the
markings (the drake's black and white, the gull's grey back and black
wingtips, the puffin's face and bill).

Run from the repository root: python3 tools/animals/seabird_art.py
"""
from PIL import Image

ENT = "assets/textures/entities/"

# [dark, mid, light] each coat's shading is moved between.
COATS = {
    "eider": [(72, 48, 28), (118, 84, 52), (160, 124, 84)],
    "gull": [(222, 223, 224), (238, 239, 240), (250, 250, 248)],
    "puffin": [(14, 14, 16), (30, 30, 34), (58, 58, 64)],
}


def _lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def _ramp(pal, t):
    t = max(0.0, min(1.0, t))
    if t < 0.5:
        a, b, k = pal[0], pal[1], t / 0.5
    else:
        a, b, k = pal[1], pal[2], (t - 0.5) / 0.5
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def recolour(src, dst, pal):
    im = Image.open(src).convert("RGB")
    px = im.load()
    lums = [_lum(px[x, y]) for y in range(im.height) for x in range(im.width)]
    lo, hi = min(lums), max(lums)
    out = Image.new("RGB", im.size)
    op = out.load()
    for y in range(im.height):
        for x in range(im.width):
            op[x, y] = _ramp(pal, (_lum(px[x, y]) - lo) / max(1.0, hi - lo))
    out.save(dst)


if __name__ == "__main__":
    for sp, pal in COATS.items():
        recolour(ENT + "surface_coat_duck.png", ENT + "surface_coat_%s.png" % sp, pal)
        print("wrote", ENT + "surface_coat_%s.png" % sp)
