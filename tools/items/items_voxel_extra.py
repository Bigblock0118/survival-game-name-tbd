"""Voxel cell models for the held models that were still smooth (Kyle,
2026-12-19: every item in the blocky voxel style of Block's sheet 12 models),
and for plants whose crossed sprite read wrong (Kyle, 2026-12-20: sphagnum
moss looked like long grass; it is now a low, lumpy moss cushion).

Writes assets/models/voxel_items_extra.json in the voxelized.json format
(id -> {"v": cell size m, "o": origin m, "c": [[x, y, z, r, g, b], ...]}), which
VoxelItems merges with voxelized.json: "held.<id>" models, named by `held.<id>`
entries in data/textures.json, for the ground axe, ground adze (knee-hafted)
and panning dish, made from their approved ground box models
(assets/models/voxel_items.json) in the hand's frame (grip at the origin,
head up +Y, like the pack tools in voxelized.json).

Run from the repository root: python3 tools/items/items_voxel_extra.py
"""
import json
import math
import os
import random

OUT = "assets/models/voxel_items_extra.json"


class Grid:
    def __init__(self, v):
        self.v = v
        self.c = {}

    def box(self, x0, y0, z0, x1, y1, z1, col):
        """Fill cells x0..x1-1 (and so on) with col: an (r, g, b) or a function (x, y, z) -> (r, g, b)."""
        for x in range(x0, x1):
            for y in range(y0, y1):
                for z in range(z0, z1):
                    self.c[(x, y, z)] = col(x, y, z) if callable(col) else col

    def clear(self, x0, y0, z0, x1, y1, z1):
        for x in range(x0, x1):
            for y in range(y0, y1):
                for z in range(z0, z1):
                    self.c.pop((x, y, z), None)

    def entry(self, centre=True):
        xs = [k[0] for k in self.c]; ys = [k[1] for k in self.c]; zs = [k[2] for k in self.c]
        mx, my, mz = min(xs), min(ys), min(zs)
        nx, nz = max(xs) - mx + 1, max(zs) - mz + 1
        cells = sorted([k[0] - mx, k[1] - my, k[2] - mz] + list(col) for k, col in self.c.items())
        o = [round(-nx * self.v / 2, 4), 0.0, round(-nz * self.v / 2, 4)] if centre else [0.0, 0.0, 0.0]
        return {"v": self.v, "o": o, "c": cells}


# --- held models from the ground box models ------------------------------------

def _boxes_to_cells(boxes, step):
    cells = {}
    for b in boxes:
        x0, y0, z0, x1, y1, z1 = [round(v / step) for v in b[:6]]
        for x in range(x0, x1):
            for y in range(y0, y1):
                for z in range(z0, z1):
                    cells[(x, y, z)] = (b[6], b[7], b[8])
    return cells


def held_flat(ground, item, scale, lift, forward):
    """item's ground model as it is (lying flat), scaled, for something held
    level in the hand like a dish: its base lift metres below the grip and its
    centre forward metres ahead of it (HeldModels turns model +X to face +Z)."""
    step = 0.015
    g = Grid(step * scale)
    g.c = _boxes_to_cells(ground[item], step)
    e = g.entry()
    e["o"][1] = -lift
    e["o"][0] = round(e["o"][0] + forward, 4)
    return e


def held_from_ground(ground, item, scale, head_far, grip_frac):
    """Stand item's ground model up for the hand: its long axis (x) up +Y, its
    width (z) along Z and its thickness (y) along X, so that once HeldModels
    turns a held.<id> model -90 degrees about Y (model -Z to world +X) the head
    spreads sideways like the pack tools; the head end up; the grip at
    grip_frac of the length from the butt. Returns a cells entry."""
    step = 0.015
    cells = _boxes_to_cells(ground[item], step)
    xs = [k[0] for k in cells]
    lo, hi = min(xs), max(xs)
    out = {}
    for (x, y, z), col in cells.items():
        up = (hi - x) if not head_far else (x - lo)    # butt at 0
        out[(y, up, z)] = col
    g = Grid(step * scale)
    g.c = out
    e = g.entry(centre=False)
    xs = [c[0] for c in e["c"]]; zs = [c[2] for c in e["c"]]; ys = [c[1] for c in e["c"]]
    v = e["v"]
    e["o"] = [round(-(max(xs) + 1) * v / 2, 4), round(-(max(ys) + 1) * v * grip_frac, 4), round(-(max(zs) + 1) * v / 2, 4)]
    return e


def held_knee_adze(ground, item, scale, grip_frac):
    """The adze for the hand: a knee haft, the handle up +Y and the stone blade
    lashed on the foot, sticking out sideways at right angles to the handle.
    It points along model +Z, which HeldModels' -90 degree turn about Y makes
    the tool frame's -X: on screen the same side as the pack stone axe's head
    (checked in first-person renders through the chop motion), so both swing
    edge first. Unlike the axe's head the blade lies flat
    (thin up and down, its edge across), as an adze's does. Made from the
    ground model's haft and blade cells."""
    step = 0.015
    cells = _boxes_to_cells(ground[item], step)
    stone = {k: c for k, c in cells.items() if is_stone(*c)}
    haft = {k: c for k, c in cells.items() if k not in stone}
    bx0 = min(k[0] for k in stone)
    hx0 = min(k[0] for k in haft)
    out = {}
    top = 0
    for (x, y, z), col in haft.items():
        if x >= bx0:
            continue                       # the haft's end under the blade becomes the foot
        out[(y, x - hx0, z)] = col
        top = max(top, x - hx0)
    y0 = min(k[1] for k in stone)
    for (x, y, z), col in stone.items():
        out[(z, top + 1 + (y - y0), x - bx0 + 1)] = col     # out from the knee, lying flat
    for (x, y, z), col in haft.items():
        if x >= bx0:
            out[(z, top - 1 + y, x - bx0 + 1)] = col        # the foot under the blade
    lash = (196, 164, 112)
    zs_st = [k[2] for k in stone]
    for d in range(0, 3):
        for w in range(min(zs_st) + 1, max(zs_st)):
            out[(w, top + 1, d)] = lash                       # the knee lashing
    g = Grid(step * scale)
    g.c = out
    e = g.entry(centre=False)
    v = e["v"]
    ys2 = [c[1] for c in e["c"]]
    mx = min(k[0] for k in out)            # the handle's cells are x 0..1 and z -1..0 before entry() shifts them
    mz = min(k[2] for k in out)
    e["o"] = [round((mx - 1.0) * v, 4), round(-(max(ys2) + 1) * v * grip_frac, 4), round(mz * v, 4)]
    return e


def head_side(ground, item, stone_pred):
    """True when the stone head is at the +x end of the ground model."""
    xs = [((b[0] + b[3]) / 2) for b in ground[item] if stone_pred(b[6], b[7], b[8])]
    return sum(xs) / max(1, len(xs)) > 0


def is_stone(r, g, b):
    return abs(r - g) < 18 and abs(g - b) < 18 and r < 200 or (g > r and g > b)


# --- plant models --------------------------------------------------------------

# Sphagnum grows as a dense cushion of upright stems packed side by side, each
# topped by a small starry head (capitulum) 1-2 cm across: from above a bog
# hummock is a lumpy carpet of tiny heads in yellow-green, green and, in many
# species (S. capillifolium, S. rubellum, S. magellanicum), wine red to rose,
# with ochre-brown dead stems below and peat at the foot.
SPHAGNUM_HEADS = [
    # 1: a green hummock (S. palustre, S. papillosum)
    [(128, 150, 62), (108, 136, 54), (146, 160, 84), (96, 122, 48), (156, 160, 90)],
    # 2: a red-and-green hummock (S. capillifolium among green moss)
    [(118, 52, 50), (140, 72, 64), (128, 150, 62), (108, 136, 54), (146, 116, 62), (100, 46, 46)],
]
SPHAGNUM_GAP = (74, 96, 42)       # shade between the heads
SPHAGNUM_STEMS = [(104, 118, 56), (118, 108, 60), (104, 86, 50)]   # top to bottom
SPHAGNUM_PEAT = (72, 54, 36)


def sphagnum_hummock(variant):
    """A moss cushion about 0.5 m across and up to 0.15 m high (the plant's
    height_m), set on the block top, centred: a few overlapping low domes with
    a ragged edge, its top in heads and its sides in stems."""
    v = 0.02
    rnd = random.Random(911 + variant * 37)
    heads = SPHAGNUM_HEADS[variant - 1]
    domes = [(0.0, 0.0, 0.2, 0.13 + 0.02 * variant)]
    for _ in range(3):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.uniform(0.05, 0.1)
        domes.append((math.cos(a) * r, math.sin(a) * r, rnd.uniform(0.1, 0.15), rnd.uniform(0.06, 0.12)))
    g = Grid(v)
    top = {}
    n = 14
    for x in range(-n, n):
        for z in range(-n, n):
            cx, cz = (x + 0.5) * v, (z + 0.5) * v
            h = 0.0
            for dx, dz, r, dh in domes:
                d = math.hypot(cx - dx, cz - dz) / r
                if d < 1.0:
                    h = max(h, dh * (1.0 - d * d) ** 0.6)
            cells = int(round(h / v + rnd.uniform(-0.5, 0.5)))
            if cells < 1:
                continue
            top[(x, z)] = cells
    # no loose specks round the edge: a column needs two neighbours
    for _ in range(2):
        top = {k: hc for k, hc in top.items()
               if sum((k[0] + dx, k[1] + dz) in top for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 2}
    for (x, z), hc in sorted(top.items()):
        # heads come in little groups of two by two, each with its own colour
        grp = random.Random((x // 2) * 7919 + (z // 2) * 104729 + variant)
        base = heads[grp.randrange(len(heads))]
        for y in range(hc):
            if y == hc - 1:
                c = SPHAGNUM_GAP if rnd.random() < 0.12 else base
                if rnd.random() < 0.3:   # each head a shade lighter or darker
                    k = rnd.uniform(0.88, 1.1)
                    c = tuple(min(255, int(ch * k)) for ch in c)
            elif y == 0 and hc > 1:
                c = SPHAGNUM_PEAT
            else:
                f = 1.0 - y / max(1, hc - 1)
                c = SPHAGNUM_STEMS[min(2, int(f * 3))]
            g.c[(x, y, z)] = c
        if hc >= 3 and rnd.random() < 0.1:   # a head standing proud of the carpet
            g.c[(x, hc, z)] = base
    e = g.entry()
    return e


def main():
    ground = json.load(open("assets/models/voxel_items.json"))
    out = {"_about": "Voxel cell models (VoxelItems merges these with voxelized.json): held models (held.<id>) for the ground axe, adze and panning dish, and plant models (plant.<species>_<stage>_<n>, named by `plant.` entries in data/textures.json models) for sphagnum moss. Made by tools/items/items_voxel_extra.py (Kyle, 2026-12-19); regenerate, don't hand-edit."}
    out["held.hafted_ground_axe"] = held_from_ground(ground, "hafted_ground_axe", 1.8, head_side(ground, "hafted_ground_axe", is_stone), 0.3)
    out["held.hafted_stone_adze"] = held_knee_adze(ground, "hafted_stone_adze", 1.4, 0.3)
    out["held.panning_dish"] = held_flat(ground, "panning_dish", 1.3, -0.05, 0.12)
    for n in (1, 2):
        out["plant.sphagnum_mature_%d" % n] = sphagnum_hummock(n)
    with open(OUT, "w") as f:
        f.write("{\n")
        keys = list(out)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(out[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    print("wrote", OUT, len(keys) - 1, "models")


if __name__ == "__main__":
    main()
