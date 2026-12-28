"""Block textures for bog iron (Block, 2026-12-27, its own ore under the fen's peat;
docs/roadmap/iron-ore-and-slate.md), 64 px per 1 m face in the style of docs/texture_style.md:
  bog_iron        dark, peaty ground packed with rounded, rusty nodules: orange-brown knobs with
                  dark cores, stained round their edges (limonite in the rock is smooth and earthy,
                  so the two read apart)
  loose_bog_iron  loose gravel's stones recoloured to rusty nodules, the dark gaps kept
Built on the game's own peat and loose gravel textures, so the drawing style matches.
usage: python3 -I tools/ground/bog_iron_textures.py [OUT_DIR]   (from the repository root)"""
import sys
import numpy as np
from PIL import Image

BLK = "assets/textures/blocks"
OUT = sys.argv[1] if len(sys.argv) > 1 else BLK
N = 64


def load(name):
    return np.asarray(Image.open("%s/%s.png" % (BLK, name)).convert("RGB")).astype(np.float32)


def save(name, a):
    Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), "RGB").save("%s/%s.png" % (OUT, name))
    print("wrote", name)


def wrap_dist(cx, cy):
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    dx = np.abs(xx - cx)
    dy = np.abs(yy - cy)
    return np.sqrt(np.minimum(dx, N - dx) ** 2 + np.minimum(dy, N - dy) ** 2), xx, yy


def bog_iron():
    peat = load("peat_side")
    lum = peat.mean(-1, keepdims=True) / peat.mean()
    a = np.asarray((74, 42, 26), np.float32) * lum   # peat's grain in a rusty brown crust
    r = np.random.default_rng(31050)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    clump = np.zeros((N, N), np.float32)
    for _ in range(9):   # nodules gather in clumps
        cx, cy = float(r.uniform(0, N)), float(r.uniform(0, N))
        d, _, _ = wrap_dist(cx, cy)
        clump = np.maximum(clump, np.clip(1.0 - d / 16.0, 0, 1))
    for _ in range(90):
        cx, cy = float(r.uniform(0, N)), float(r.uniform(0, N))
        if r.uniform() > 0.25 + clump[int(cy) % N, int(cx) % N] * 0.9:
            continue
        rad = float(r.uniform(1.2, 3.6))
        tone = float(r.uniform(0.86, 1.1))
        d, xx, yy = wrap_dist(cx, cy)
        ang = np.arctan2(yy - cy, xx - cx)
        edge = rad * (1.0 + 0.28 * np.sin(ang * 3 + float(r.uniform(0, 6))))   # knobbly, not round
        body = d <= edge
        col = np.asarray((122, 64, 34), np.float32) * tone
        a[body] = col
        a[body & ((xx - cx + yy - cy) < -rad * 0.4)] = np.asarray((152, 86, 44), np.float32) * tone   # lit side
        a[body & ((xx - cx + yy - cy) > rad * 0.5)] = col * 0.76
        if r.uniform() < 0.3:
            a[d <= rad * 0.3] = (70, 38, 24)   # a pore
    for _ in range(80):   # pores and dark specks in the crust
        x, y = int(r.integers(0, N)), int(r.integers(0, N))
        a[y, x] = (52, 30, 20)
    save("bog_iron", a)


def loose():
    g = load("loose_gravel")
    lum = g.mean(-1)
    ref = lum.mean()
    t = lum / ref
    out = np.asarray((104, 54, 30), np.float32)[None, None, :] * t[..., None]
    dark = t < 0.8
    out[dark] = out[dark] * 0.6 + np.asarray((36, 24, 16), np.float32) * 0.4   # peaty dark between the lumps
    r = np.random.default_rng(31051)
    for _ in range(70):
        x, y = int(r.integers(0, N)), int(r.integers(0, N))
        if t[y, x] > 1.05:
            out[y, x] = (146, 82, 42)
    save("loose_bog_iron", out)


bog_iron()
loose()
