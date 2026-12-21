"""Blood drop decals for wounded animals (Wounds, the `blood` entity).

Block's question 219: a blood decal texture in place of the flat splashes.
Draws a 2x2 atlas of four drop patterns (128 px each, about 0.5 m across, so
near 64 px per metre like the block art). The soft version this script first drew was
replaced by the `--blocky` one (Block's pick, question 1350); the soft mode stays as the
source the blocky patterns are cut from.
Each pattern is a few round drops with a darker rim where blood pools as it
dries, satellite specks and a short smear in the direction of travel; the
alpha falls off softly at the edges so it sits on grass, dirt or snow. Colour
stays a deep, slightly brown red (EntityViews tints it darker and browner as
the drop ages). Fixed seed, numpy + Pillow only.

    python tools/fx/blood_art.py [out.png] [preview.png]
    python tools/fx/blood_art.py --blocky [out.png] [preview.png]

`--blocky` (Block's rule that every texture is blocky and voxel-like, 2026-12-18):
the same four patterns cut down to 32 px each (64 px per metre like the block
art), hard-edged, three flat tones (a dark dried rim, the body, a wet glint on
the thick middle of a big drop). The game draws it with nearest filtering.
"""
import sys
import numpy as np
from PIL import Image

N = 128
rng = np.random.default_rng(219)
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)


def blob(cx, cy, r, wob):
    """A slightly irregular round drop: distance field normalised to its radius."""
    ang = np.arctan2(yy - cy, xx - cx)
    k = rng.uniform(0, 6.28, 3)
    rr = r * (1.0 + wob * (0.5 * np.sin(3 * ang + k[0]) + 0.3 * np.sin(5 * ang + k[1]) + 0.2 * np.sin(7 * ang + k[2])))
    return np.hypot(xx - cx, yy - cy) / rr


def smear(x0, y0, x1, y1, w):
    d = np.array([x1 - x0, y1 - y0], np.float32)
    L = float(np.hypot(*d)) + 1e-6
    d /= L
    t = np.clip(((xx - x0) * d[0] + (yy - y0) * d[1]) / L, 0, 1)
    px, py = x0 + t * L * d[0], y0 + t * L * d[1]
    width = w * (1.0 - 0.8 * t)            # tapers off
    return np.hypot(xx - px, yy - py) / np.maximum(width, 0.3)


def pattern(i):
    a = np.zeros((N, N), np.float32)       # coverage
    rim = np.zeros((N, N), np.float32)     # darker dried edge
    heading = rng.uniform(0, 6.28)
    n_main = [1, 2, 3, 2][i]
    for k in range(n_main):
        cx = N / 2 + rng.normal(0, 14)
        cy = N / 2 + rng.normal(0, 14)
        r = rng.uniform(9, 16) if k == 0 else rng.uniform(5, 10)
        d = blob(cx, cy, r, 0.18)
        cov = np.clip((1.15 - d) / 0.25, 0, 1)
        a = np.maximum(a, cov)
        rim = np.maximum(rim, np.clip(1 - np.abs(d - 0.92) / 0.12, 0, 1) * cov)
        # a tail smeared the way the animal ran
        L = rng.uniform(10, 22)
        x1 = cx + np.cos(heading) * (r + L)
        y1 = cy + np.sin(heading) * (r + L)
        s = smear(cx, cy, x1, y1, r * 0.45)
        a = np.maximum(a, np.clip((1.1 - s) / 0.3, 0, 1) * 0.9)
    for _ in range(rng.integers(8, 16)):   # satellite specks
        ang = heading + rng.normal(0, 0.9)
        dist = rng.uniform(18, 52)
        cx = N / 2 + np.cos(ang) * dist
        cy = N / 2 + np.sin(ang) * dist
        d = blob(cx, cy, rng.uniform(1.2, 3.5), 0.1)
        a = np.maximum(a, np.clip((1.1 - d) / 0.3, 0, 1) * rng.uniform(0.7, 1.0))
    # keep inside the tile, soft edge
    edge = np.clip(np.minimum.reduce([xx, yy, N - 1 - xx, N - 1 - yy]) / 6.0, 0, 1)
    a *= edge
    # colour: deep red, darker at the rim and in the thick middle, a little grain
    grain = rng.normal(0, 0.035, (N, N)).astype(np.float32)
    base = np.array([0.36, 0.035, 0.03], np.float32)
    dark = np.array([0.17, 0.02, 0.02], np.float32)
    mix = np.clip(rim * 0.8 + grain * 2, 0, 1)[..., None]
    col = base * (1 - mix) + dark * mix
    col = np.clip(col + grain[..., None] * 0.3, 0, 1)
    # a faint wet highlight on the big drops
    hl = np.clip(a - 0.85, 0, 1) * 0.25
    col = np.clip(col + hl[..., None], 0, 1)
    rgba = np.dstack([col, np.clip(a * 0.95, 0, 1)])
    return (rgba * 255).astype(np.uint8)


BLOCKY_N = 32
TONES = {
    "rim": (50, 6, 8),
    "body": (84, 12, 12),
    "glint": (116, 26, 24),
}


def blocky(rgba):
    """One soft 128 px pattern cut down to a hard-edged 32 px pixel pattern."""
    k = N // BLOCKY_N
    a = rgba[..., 3].astype(np.float32) / 255.0
    cov = a.reshape(BLOCKY_N, k, BLOCKY_N, k).mean(axis=(1, 3))
    solid = cov > 0.3
    pad = np.pad(solid, 1, constant_values=False)
    inner = solid & pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
    inner2 = inner & np.pad(inner, 1, constant_values=False)[:-2, 1:-1] & np.pad(inner, 1, constant_values=False)[2:, 1:-1]
    out = np.zeros((BLOCKY_N, BLOCKY_N, 4), np.uint8)
    out[solid] = TONES["rim"] + (255,)
    out[inner] = TONES["body"] + (255,)
    # a wet glint: the upper-left pixel of the thick middle of a big drop
    pad2 = np.pad(inner2, 1, constant_values=False)
    glint = inner2 & ~pad2[:-2, 1:-1] & ~pad2[1:-1, :-2]
    out[glint] = TONES["glint"] + (255,)
    return out


def main():
    args = [x for x in sys.argv[1:] if x != "--blocky"]
    is_blocky = "--blocky" in sys.argv[1:]
    out = args[0] if args else ("assets/textures/fx/blood_drops_blocky_2x2.png" if is_blocky else "/tmp/blood_drops_soft_2x2.png")
    if len(args) > 1:
        sys.argv = [sys.argv[0], out, args[1]]
    else:
        sys.argv = [sys.argv[0], out]
    atlas = np.zeros((N * 2, N * 2, 4), np.uint8)
    for i in range(4):
        atlas[(i // 2) * N:(i // 2 + 1) * N, (i % 2) * N:(i % 2 + 1) * N] = pattern(i)
    if is_blocky:
        n = BLOCKY_N
        small = np.zeros((n * 2, n * 2, 4), np.uint8)
        for i in range(4):
            tile = atlas[(i // 2) * N:(i // 2 + 1) * N, (i % 2) * N:(i % 2 + 1) * N]
            small[(i // 2) * n:(i // 2 + 1) * n, (i % 2) * n:(i % 2 + 1) * n] = blocky(tile)
        atlas = small
    Image.fromarray(atlas, "RGBA").save(out)
    if len(sys.argv) > 2:
        # preview: the atlas on grass, dirt and snow-ish grounds, 3x
        grounds = [(92, 98, 58), (112, 86, 62), (225, 228, 232)]
        tiles = []
        im = Image.fromarray(atlas, "RGBA")
        if is_blocky:
            im = im.resize((N * 2, N * 2), Image.NEAREST)   # shown at the soft one's size
        for g in grounds:
            bg = Image.new("RGBA", im.size, g + (255,))
            noise = (np.random.default_rng(1).normal(0, 10, (N * 2, N * 2, 1)) + np.array(g)).clip(0, 255).astype(np.uint8)
            bg = Image.fromarray(np.dstack([noise, np.full((N * 2, N * 2), 255, np.uint8)]), "RGBA")
            tiles.append(Image.alpha_composite(bg, im))
        sheet = Image.new("RGBA", (N * 2 * 3 + 40, N * 2 + 20), (30, 26, 22, 255))
        for k, t in enumerate(tiles):
            sheet.paste(t, (10 + k * (N * 2 + 10), 10))
        sheet = sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)
        sheet.save(sys.argv[2])


if __name__ == "__main__":
    main()
