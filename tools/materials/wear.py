"""The "used" wear on made block faces (Block, 2026-12-29, decision card: "B:
used"): dirt settled in the joints, stains, specks, runs and a few rubbed pale
spots, at about the face's own brightness (the mean is held between 0.93 and
1.03 of the clean face's).  pack.py lays it over a packed face.

Every mark comes from value noise that wraps at the face's edges, seeded by the
face's name, so a face packs the same every time and still tiles.  A wall and its
clay or moss packing share a seed, so packing a wall does not move its stains."""
import re
import zlib

import numpy as np

LUM = np.array((0.3, 0.6, 0.1))
# White coats take less: at full strength they read as marble, not as a used wall.
STRENGTH = {"limewash": 0.35, "lime_plaster": 0.4, "brick_wall_limewashed": 0.5}


def noise(cells, seed, cells_y=None):
    """Tileable value noise on 64x64, 0..1."""
    cy = cells_y or cells
    g = np.random.default_rng(seed).random((cy, cells))
    y, x = np.mgrid[0:64, 0:64] + 0.5
    fx, fy = x * cells / 64.0, y * cy / 64.0
    ix, iy = np.floor(fx).astype(int), np.floor(fy).astype(int)
    tx, ty = fx - ix, fy - iy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)

    def at(i, j):
        return g[j % cy, i % cells]

    top = at(ix, iy) * (1 - tx) + at(ix + 1, iy) * tx
    bottom = at(ix, iy + 1) * (1 - tx) + at(ix + 1, iy + 1) * tx
    return top * (1 - ty) + bottom * ty


def mix(rgb, colour, amount):
    m = np.clip(amount, 0, 1)[..., None]
    return rgb * (1 - m) + np.array(colour, float) * m


def seed_of(name):
    return zlib.crc32(re.sub("_(clay|moss)(?=_|$)", "", name).encode())


def wear(face, name):
    """face: 64x64 RGBA, 0..255, height in alpha.  Returns the worn colours."""
    rgb, h = face[..., :3].astype(float), face[..., 3] / 255.0
    seed = seed_of(name)
    grime = noise(9, seed) * 0.6 + noise(19, seed + 1) * 0.4
    streak = noise(27, seed + 2, cells_y=5)
    fleck = noise(32, seed + 3)
    deep = np.clip((1.0 - h) * 3.0, 0, 1)
    lum = rgb @ LUM
    clean = lum.mean()
    dark = np.clip((lum.mean() - lum) / 35.0, 0, 1)    # joints drawn in colour, where the height says nothing
    # Dirt stays off a light packing or mortar that stands a little deep: it has to keep reading.
    crevice = np.maximum(deep, dark) * np.clip(1.0 - (lum - clean) / 12.0, 0.25, 1.0)
    rgb = mix(rgb, (54, 44, 38), crevice * 0.34)                                 # dirt in the joints
    rgb = mix(rgb, (84, 68, 50), np.clip((grime - 0.5) * 4, 0, 1) * 0.24)        # stains
    rgb = mix(rgb, (36, 30, 27), np.clip((fleck - 0.74) * 8, 0, 1) * 0.3)        # specks and pits
    rgb = mix(rgb, (48, 40, 34), np.clip((streak - 0.64) * 5, 0, 1) * 0.2)       # runs and scratches
    scuff = np.clip((noise(24, seed + 4) - 0.74) * 6, 0, 1) * (1 - crevice)
    rgb = mix(rgb, (214, 200, 172), scuff * 0.22)                                # rubbed pale spots
    k = STRENGTH.get(name, 1.0)
    rgb = face[..., :3] * (1 - k) + rgb * k
    now = (rgb @ LUM).mean()
    rgb = rgb * (np.clip(now, clean * 0.93, clean * 1.03) / now)
    return np.clip(rgb, 12, 243)
