"""Side textures for worn path blocks (asked for by Kyle, 2026-12-22: the side
of a trail or packed earth block at a step was plain dark dirt with a hard
edge, unlike the grass block's side with its green fringe).
  trail_earth_side_*   dug dirt below, a band of the trail's paler, dustier
                       earth along the top (the trodden crust), a few roots
                       and a sparse ragged strip of dry, flattened grass hanging
                       over the lip
  packed_earth_side_*  dug dirt below, a thin pale hard crust along the top
                       with a few pebbles pressed in it and fewer roots; no
                       grass
The top edge of a side texture is what a half-height step shows first
(blocks.gdshader shifts a half block's sides up half a block), so the band
reads on 0.5 m steps as on whole blocks. Built from the game's own dirt and
path top textures so the colours match (docs/texture_style.md): flat light,
seamless left to right, restrained detail.
usage: python3 -I tools/ground/trail_side_textures.py BLOCK_DIR [OUT_DIR]"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw

BLK = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else BLK
S = 4            # drawn at 4x, then scaled down
N = 64 * S


def rng(s):
    return np.random.default_rng(s)


def load(name):
    return np.asarray(Image.open(os.path.join(BLK, name + ".png")).convert("RGB"), np.float32)


def up(a):
    return np.asarray(Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((N, N), Image.BICUBIC), np.float32)


def wave(seed, n_waves, amp):
    """A wavy line across the tile that wraps left to right (sum of whole sine waves)."""
    r = rng(seed)
    x = np.arange(N) / N * 2 * np.pi
    o = np.zeros(N)
    for k in range(1, n_waves + 1):
        o += r.uniform(0.3, 1.0) / k * np.sin(k * x + r.uniform(0, 2 * np.pi))
    o /= np.abs(o).max()
    return o * amp


def fine(seed, n=N):
    w = rng(seed).standard_normal((n, n))
    f = np.fft.fft2(w)
    k = np.sqrt((np.fft.fftfreq(n)[:, None] * n) ** 2 + (np.fft.fftfreq(n)[None, :] * n) ** 2)
    f[(k < 6) | (k > 40)] = 0
    o = np.real(np.fft.ifft2(f))
    return o / o.std()


def crust(base, top, seed, depth_px, edge_px, amount):
    """Blend the path top's colour (with its own fine grain) into the top band
    of the dirt, the band's lower edge wavy and soft."""
    t = up(top)
    mean = t.reshape(-1, 3).mean(0)
    # the top's grain without its path streaks: its mean plus a muted copy of its noise
    grain = mean + (t - t.mean((0, 1))) * 0.35 + fine(seed)[..., None] * 3.0
    line = depth_px * S + wave(seed + 1, 6, 1.6 * S) + wave(seed + 2, 24, 0.7 * S)
    y = np.arange(N)[:, None]
    w = np.clip((line[None, :] - y) / (edge_px * S) + 0.5, 0, 1) * amount
    # the very lip a touch lighter (dust, polish), easing into the band
    lip = np.clip(1 - y / (2.5 * S), 0, 1)[:, :, None] * 6.0
    return base * (1 - w[..., None]) + (grain + lip) * w[..., None]


def roots(img, seed, count, color, top_px, len_px):
    """Thin dark roots hanging from the crust into the dirt."""
    im = Image.fromarray(img.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    r = rng(seed)
    for _ in range(count):
        x = r.uniform(0, N)
        y = top_px * S + r.uniform(-1, 2) * S
        L = r.uniform(0.5, 1.0) * len_px * S
        ang = np.pi / 2 + r.uniform(-0.5, 0.5)
        segs = 5
        pts = [(x, y)]
        for _ in range(segs):
            ang += r.uniform(-0.45, 0.45)
            x += np.cos(ang) * L / segs
            y += np.sin(ang) * L / segs
            pts.append((x, y))
        for dx in (-N, 0, N):   # wrap left to right
            d.line([(px + dx, py) for px, py in pts], fill=tuple(int(c) for c in color), width=max(1, int(0.55 * S)))
    return np.asarray(im, np.float32)


def fringe(img, seed, count, colors, len_px):
    """A sparse, ragged strip of dry grass hanging over the lip: short blades
    leaning and drooping down the face, in clumps with gaps of bare crust."""
    im = Image.fromarray(img.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    r = rng(seed)
    clumps = r.uniform(0, N, size=max(1, count // 6))
    for i in range(count):
        cx = clumps[i % len(clumps)] + r.normal(0, 3.5 * S)
        L = r.uniform(0.35, 1.0) * len_px * S
        lean = r.uniform(-0.6, 0.6)
        col = np.array(colors[r.integers(len(colors))], np.float32) * r.uniform(0.9, 1.08)
        pts = []
        for k in range(6):
            t = k / 5
            pts.append((cx + lean * L * t, -0.5 * S + L * t + 0.3 * L * t * t * abs(lean)))
        wdt = max(1, int(r.uniform(0.6, 1.0) * S))
        for dx in (-N, 0, N):
            d.line([(px + dx, py) for px, py in pts], fill=tuple(int(c) for c in col.clip(0, 255)), width=wdt)
    return np.asarray(im, np.float32)


def pebbles(img, seed, count, top_px, colors):
    """A few small pebbles pressed flush in the crust."""
    im = Image.fromarray(img.clip(0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    r = rng(seed)
    for _ in range(count):
        x = r.uniform(0, N)
        y = r.uniform(0.6, top_px) * S
        rx = r.uniform(0.6, 1.3) * S
        ry = rx * r.uniform(0.6, 0.9)
        col = tuple(int(c) for c in colors[r.integers(len(colors))])
        for dx in (-N, 0, N):
            d.ellipse([x + dx - rx, y - ry, x + dx + rx, y + ry], fill=col)
    return np.asarray(im, np.float32)


def down(img):
    return np.asarray(Image.fromarray(img.clip(0, 255).astype(np.uint8)).resize((64, 64), Image.LANCZOS))


def save(a, name):
    Image.fromarray(a, "RGB").save(os.path.join(OUT, name + ".png"))


# dry and flattened blades: straw and faded olive, duller than the grass side's green
DRY = [(150, 138, 84), (128, 120, 72), (112, 112, 66), (160, 146, 96), (98, 102, 60), (92, 108, 58), (104, 118, 64)]


def trail_side(v):
    base = up(load("dirt_%d" % v))
    img = crust(base, load("trail_earth_%d" % v), 100 + v, depth_px=11.0, edge_px=5.0, amount=0.9)
    img = roots(img, 200 + v, 5, (74, 54, 38), 8.5, 9)
    img = pebbles(img, 300 + v, 3, 7, [(150, 140, 126), (118, 110, 100)])
    img = fringe(img, 400 + v, 52, DRY, 8)
    return down(img)


def packed_side(v):
    base = up(load("dirt_%d" % v))
    img = crust(base, load("packed_earth_%d" % v), 500 + v, depth_px=9.0, edge_px=4.0, amount=0.95)
    img = roots(img, 600 + v, 3, (76, 56, 40), 7.0, 6)
    img = pebbles(img, 700 + v, 6, 4.5, [(160, 152, 140), (128, 122, 112), (104, 98, 90)])
    return down(img)


for v in (1, 2):
    save(trail_side(v), "trail_earth_side_%d" % v)
    save(packed_side(v), "packed_earth_side_%d" % v)
