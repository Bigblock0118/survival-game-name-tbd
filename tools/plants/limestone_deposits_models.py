"""The red ochre seams and pyrite nodules lying flat in bare limestone (Kyle,
2026-12-28: "make it more flat to the rock"): two voxel looks each, and how the
spot looks dug out.

A deposit is a thin patch in the rock's face, one or two cells high. The
cells are 1/64 m, as big as the ground textures' pixels, so its ragged edge
reads as part of the stone. The colours are those of the art pack Kyle handed
over the same day, whose mounds these replace.
Used by plants_voxel.py like the other species modules; run alone from the
repository root it writes just these models into assets/models/voxel_plants.json:
    python3 tools/plants/limestone_deposits_models.py
Then bake their far sprites: python3 tools/plants/far_sprites.py ochre_seam,pyrite_nodules
"""
import json
import math

OUT = "assets/models/voxel_plants.json"
V = 1.0 / 64.0
REACH = 27     # cells from the middle: no patch turned any way leaves its 1 m block


def pal(s):
    return [tuple(bytes.fromhex(a)) for a in s.split()]


IRON = pal("421f20 5c2420 782e20 943722 a13824 b74428 cf512d de6838")
STAIN = pal("4a3129 633c2e 7c4731 975234 ae6740 bf8051 d29968 dfae79")
STONE = pal("8d7f6d 9f907a b4a58d c8bda3 dad0b5")
EARTH = pal("514a41 62594b 6e5f4c 7d6a52 8e7d67 a08c70 b59c7a")
BRASS = pal("695836 836e45 998252 b49f65 cab479 dbc78d ebdba9 f8ecbf")


def noise(x, z, seed):
    """0-1, the same for the same cell."""
    n = (x * 374761393 + z * 1836311903 + seed * 668265263) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def smooth(x, z, step, seed):
    """`noise` smoothed over patches `step` cells wide."""
    gx, gz = x / step, z / step
    ix, iz = math.floor(gx), math.floor(gz)
    fx, fz = gx - ix, gz - iz
    fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
    a = noise(ix, iz, seed) * (1 - fx) + noise(ix + 1, iz, seed) * fx
    b = noise(ix, iz + 1, seed) * (1 - fx) + noise(ix + 1, iz + 1, seed) * fx
    return a * (1 - fz) + b * fz


def pick(colours, k):
    return colours[min(len(colours) - 1, max(0, round(k)))]


def patch(x, z, blobs, seed):
    """How deep in the patch a cell lies: 0 at its ragged edge, 1 in the
    middle. blobs: (x, z, half length, half width, turn)."""
    best = -9.0
    for cx, cz, rx, rz, turn in blobs:
        u = (x - cx) * math.cos(turn) + (z - cz) * math.sin(turn)
        w = (z - cz) * math.cos(turn) - (x - cx) * math.sin(turn)
        best = max(best, 1.0 - math.hypot(u / rx, w / rz))
    return best + (smooth(x, z, 5, seed) - 0.5) * 0.55 + (noise(x, z, seed + 1) - 0.5) * 0.16


def model(cells):
    out = [[x + REACH, y, z + REACH, *c] for (x, y, z), c in sorted(cells.items())]
    o = round(-(REACH + 0.5) * V, 5)
    return {"v": V, "o": [o, 0.0, o], "c": out}


def area():
    for x in range(-REACH, REACH + 1):
        for z in range(-REACH, REACH + 1):
            if math.hypot(x, z) <= REACH:
                yield x, z


OCHRE = [
    [(-9, -4, 16, 8, 0.35), (8, 3, 17, 9, 0.15), (16, 9, 8, 5, 0.9)],
    [(-5, 3, 20, 7, -0.45), (9, -5, 13, 9, -0.2), (-14, 10, 8, 5, -0.8)],
]


def ochre(i, dug):
    """A seam of red earth in the stone: deep red along its middle, its edge
    paling through orange into the rock."""
    seed = 40 + i * 9
    cells = {}
    turn = (0.25, -0.4)[i]
    for x, z in area():
        d = patch(x, z, OCHRE[i], seed)
        n = noise(x, z, seed + 5)
        if dug:
            # What the stick could not reach: a thin stain with red left in it.
            if d < 0.05 or smooth(x, z, 4, seed + 7) + d * 0.2 < 0.62:
                continue
            cells[x, 0, z] = pick(STAIN, 3.4 + n * 2.4) if n < 0.8 else pick(IRON, 3.0 + n)
            continue
        if d < 0.0:
            continue
        bed = math.sin((z * math.cos(turn) - x * math.sin(turn)) * 0.75 + smooth(x, z, 7, seed + 3) * 5.0)
        patchy = smooth(x, z, 5, seed + 13)     # no light middle and dark sides: that made it look like a lump
        high = 1 + int(d > 0.3 and patchy > 0.72)     # level with the rock but for a few crumbs
        for y in range(high):
            if d < 0.12:
                c = pick(STAIN, 4.2 + n * 2.4) if n < 0.8 else pick(STONE, 1.5 + n)
            elif d < 0.24:
                c = pick(STAIN, 2.6 + n * 1.8)
            elif bed < -0.6 and smooth(x, z, 6, seed + 11) > 0.42:
                c = pick(STONE, 0.4 + n * 2.0)     # thin beds of the limestone showing through
            else:
                c = pick(IRON, 2.0 + patchy * 4.0 + (n - 0.5) * 1.6)
            cells[x, y, z] = c
    return model(cells)


PYRITE = [
    [(-6, -3, 16, 9, 0.3), (8, 4, 14, 9, -0.2)],
    [(3, -4, 15, 8, -0.5), (-7, 6, 13, 7, 0.1)],
]
# The crystals: (corner x, corner z, side, height), cube faces level with the rock.
CUBES = [
    [(-13, -8, 6, 2), (-8, -4, 8, 2), (-1, -9, 4, 2), (2, 1, 7, 2), (8, 5, 5, 2), (-4, 5, 4, 2), (12, 0, 3, 2), (-16, 0, 3, 2), (5, -4, 3, 1), (-9, 6, 2, 1), (15, 8, 2, 1)],
    [(-1, -9, 7, 2), (5, -5, 6, 2), (-9, 2, 6, 2), (-4, 7, 5, 2), (9, -13, 4, 2), (-15, 5, 4, 2), (1, 1, 4, 2), (-7, -4, 3, 2), (12, -6, 3, 1), (4, 6, 2, 1), (-12, 11, 2, 1)],
]


def pyrite(i, dug):
    """Brassy crystal faces set in a brown stain on the stone."""
    seed = 90 + i * 9
    cells = {}
    for x, z in area():
        d = patch(x, z, PYRITE[i], seed)
        n = noise(x, z, seed + 5)
        if d < 0.0 or smooth(x, z, 4, seed + 7) + d * (0.2 if dug else 0.75) < (0.52 if dug else 0.42):
            continue
        if d < 0.16:
            c = pick(EARTH, 4.2 + n * 2.0) if n < 0.6 else pick(STONE, 1.0 + n * 2)
        else:
            c = pick(EARTH, 1.2 + n * 4.0) if n < 0.85 else pick(STAIN, 2.0 + n)     # a rusty speck here and there
        cells[x, 0, z] = c
    if dug:
        for x, z, side, _high in CUBES[i][-3:]:   # crumbs left behind
            for a in range(side):
                cells[x + a, 0, z] = pick(BRASS, 2 + noise(x + a, z, seed))
        return model(cells)
    for x, z, side, high in CUBES[i]:
        for a in range(side):
            for b in range(side):
                rim = a in (0, side - 1) or b in (0, side - 1)
                for y in range(high):
                    top = y == high - 1
                    k = (5.4 if rim and side > 3 else 4.3) if top else 2.4
                    if top and not rim and (a + b) % 5 == 0:
                        k += 0.9     # a glint across the face
                    cells[x + a, y, z + b] = pick(BRASS, k + noise(x + a, z + b, seed + y) - 0.5)
    return model(cells)


class Model:
    """A finished model with the `entry()` plants_voxel.py asks its species for."""

    def __init__(self, data):
        self.data = data

    def entry(self):
        return self.data


SPECIES = {
    "ochre_seam": (lambda stage, var: Model(ochre(var - 1, stage == "dug")), ["mature", "dug"]),
    "pyrite_nodules": (lambda stage, var: Model(pyrite(var - 1, stage == "dug")), ["mature", "dug"]),
}


def main():
    """Puts the models into OUT, every other line left as it is."""
    with open(OUT) as f:
        lines = f.read().rstrip().split("\n")
    new = {}
    for sp, (fn, stages) in SPECIES.items():
        for st in stages:
            for var in (1, 2):
                new["plant.%s_%s_%d" % (sp, st, var)] = fn(st, var).entry()
    kept = [ln.rstrip(",") for ln in lines[1:-1] if ln.split('"')[1] not in new]
    kept += ["  %s: %s" % (json.dumps(k), json.dumps(v, separators=(",", ":"))) for k, v in new.items()]
    with open(OUT, "w") as f:
        f.write("{\n" + ",\n".join(kept) + "\n}\n")


if __name__ == "__main__":
    main()
