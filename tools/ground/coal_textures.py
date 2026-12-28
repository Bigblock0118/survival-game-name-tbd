"""Block textures for coal (Block, 2026-12-28; docs/roadmap/coal-seams.md), 64 px per 1 m face in
the style of docs/texture_style.md (flat light, seamless, restrained detail):
  coal_top     the seam's bedding face: near-black coal split along its cleat, a grid of fine
               joints at right angles, with a few bright glints
  coal_side    across the beds: flat bands of bright, glassy coal through dull black coal,
               broken by the upright cleat joints that make coal split into blocky lumps
  coal_rubble  shale rubble's broken stones recoloured to coal, with glints
usage: python3 -I tools/ground/coal_textures.py [OUT_DIR]   (from the repository root)"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import iron_slate_textures as base   # noqa: E402  (its helpers; it draws nothing when imported)

N = base.N
band, mix, flecks, save = base.band, base.mix, base.flecks, base.save

DULL = (40, 40, 44)
BRIGHT = (70, 72, 80)
CLEAT = (24, 24, 28)
GLINT = [(120, 124, 136), (104, 108, 120)]


def cleat(seed, step, axis):
    """Joints about `step` pixels apart (whole fractions of the tile, so they wrap), across the
    beds: each a pixel wide and broken into short runs that jog a pixel sideways, as real cleat
    dies out and starts again. 1 on a joint."""
    r = np.random.default_rng(seed)
    out = np.zeros((N, N), np.float32)
    for i in range(N // step):
        x0 = i * step + int(r.integers(0, step // 2))
        y = 0
        while y < N:
            run = int(r.integers(4, 15))
            if r.random() < 0.62:
                x = (x0 + int(r.integers(-1, 2))) % N
                for k in range(y, min(N, y + run)):
                    if axis == 0:
                        out[k, x] = 1.0
                    else:
                        out[x, k] = 1.0
            y += run + int(r.integers(1, 6))
    return out


def coal():
    side = np.zeros((N, N, 3), np.float32) + DULL
    side *= (1.0 + band(41, 2, 6, sx=4.0) * 0.05)[..., None]
    beds = band(42, 2, 6, sx=12.0)   # flat beds of bright coal through the dull
    side = mix(side, BRIGHT, np.clip(beds * 1.1 - 0.3, 0, 1) * 0.75)
    side = mix(side, BRIGHT, np.clip(band(52, 8, 14, sx=12.0) - 1.2, 0, 1) * 0.5)   # thin bright laminae
    side = mix(side, (32, 32, 36), np.clip(-beds - 0.6, 0, 1) * 0.6)
    c = cleat(43, 8, 0)
    side = mix(side, CLEAT, c * 0.6)
    side = mix(side, (58, 60, 66), np.roll(c, 1, axis=1) * (1 - c) * 0.35)   # the lit edge of each joint
    side = flecks(side, 44, 14, GLINT)
    base.save("coal_side", side)
    top = np.zeros((N, N, 3), np.float32) + DULL
    top *= (1.0 + band(45, 2, 6) * 0.06)[..., None]
    top = mix(top, BRIGHT, np.clip(band(46, 2, 5) * 0.8 - 0.2, 0, 1) * 0.6)
    c = np.maximum(cleat(47, 8, 0), cleat(48, 16, 1))
    top = mix(top, CLEAT, c * 0.6)
    top = mix(top, (58, 60, 66), np.roll(np.roll(c, 1, axis=1), 1, axis=0) * (1 - c) * 0.3)
    top = flecks(top, 49, 16, GLINT)
    base.save("coal_top", top)
    base.recolour("shale_rubble", "coal_rubble", (46, 46, 52), grain=(50, [(84, 86, 96), (120, 124, 136)]), seed=51)


coal()
