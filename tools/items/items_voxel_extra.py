"""Voxel cell models for the items that still lay on the ground as plain shapes,
and the held models that were still smooth (Kyle, 2026-12-19: every item in the
blocky voxel style of Block's sheet 12 ground models).

Writes assets/models/voxel_items_extra.json in the voxelized.json format
(id -> {"v": cell size m, "o": origin m, "c": [[x, y, z, r, g, b], ...]}), which
VoxelItems merges with voxelized.json.

- Ground models (built lying, y up, base at y = 0, centred; no "lie", so the
  ground view draws them as they are): the spinning and weaving items and the
  cloth clothes and bags, matching their voxel icons.
- Held models ("held.<id>", named by `held.<id>` entries in data/textures.json):
  the ground axe, ground adze and panning dish, made from their approved
  ground box models (assets/models/voxel_items.json) stood up in the hand's
  frame (grip at the origin, head up +Y, like the pack tools in voxelized.json).

Run from the repository root: python3 tools/items/items_voxel_extra.py
Then render the icons: python3 tools/items/voxel_icons.py
"""
import json
import os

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


def h(*k):
    """A small stable hash for pixel variation."""
    n = 2166136261
    for a in k:
        n = ((n ^ (a & 0xffffffff)) * 16777619) & 0xffffffff
    return n


def shade(col, d):
    return tuple(max(0, min(255, int(c + d))) for c in col)


# Palette, picked from the items' voxel icons (lit tops) and the game's looks.
CLOTH = (158, 150, 132)        # undyed nettle/flax cloth
CLOTH_D = (138, 130, 114)
CLOTH_L = (172, 164, 146)
YARN = (182, 172, 140)
YARN_D = (160, 150, 120)
STRAP = (112, 72, 44)          # leather ties and belts
STRAP_D = (92, 58, 36)
WOOD = (118, 82, 51)           # dark shaft wood
WOOD_D = (98, 66, 40)
PEELED = (176, 144, 106)
CLAY_RED = (150, 70, 44)
CLAY_RED_D = (122, 56, 36)
BONE = (214, 204, 182)
POLE = (140, 112, 76)
POLE_D = (118, 92, 62)
NECK = (136, 120, 94)          # the gathered, darker neck of a bag


def weave(a, b):
    """Plain weave: alternate tones cell by cell on the top, with a little noise."""
    def f(x, y, z):
        base = a if (x + z) % 2 == 0 else b
        return shade(base, (h(x, y, z) % 5) - 2)
    return f


def cloth_tone(x, y, z):
    return shade(CLOTH if (x + z) % 2 == 0 else CLOTH_D, (h(x, y, z) % 7) - 3)


# --- ground models -----------------------------------------------------------

def drop_spindle():
    """The shaft lying along x, the square red whorl near the foot and a stepped
    cop of spun thread above it, the pale notched tip at the far end."""
    g = Grid(0.01)
    L = 30
    g.box(0, 3, 3, L - 3, 4, 4, lambda x, y, z: WOOD if x % 4 else WOOD_D)   # shaft, centred in a 7-wide whorl
    g.box(L - 3, 3, 3, L, 4, 4, PEELED)                                       # pale tip
    g.box(2, 0, 0, 4, 7, 7, lambda x, y, z: CLAY_RED if (y + z) % 5 else CLAY_RED_D)   # whorl, 7 x 7, two cells thick
    for i, r in enumerate([3, 3, 2, 2, 1, 1, 1]):                             # the cop, stepped down from the whorl
        x = 4 + i
        g.box(x, 3 - r, 3 - r, x + 1, 4 + r, 4 + r, lambda xx, y, z: YARN if (y + xx) % 2 else YARN_D)
    return g.entry()


def thread():
    """A cop of spun thread standing on end: wound rows of yarn round a dark core."""
    g = Grid(0.01)
    def wound(x, y, z):
        row = y // 2
        base = YARN if (row + (x + z) // 2) % 2 == 0 else YARN_D
        return shade(base, (h(x, y, z) % 7) - 3)
    g.box(0, 0, 0, 8, 11, 8, wound)
    # Rounded: take the corner columns off.
    for x, z in [(0, 0), (7, 0), (0, 7), (7, 7)]:
        g.clear(x, 0, z, x + 1, 11, z + 1)
    g.clear(0, 10, 0, 8, 11, 8)
    g.box(1, 10, 1, 7, 11, 7, wound)                  # the top steps in
    g.box(3, 10, 3, 5, 13, 5, WOOD_D)                 # the core stick showing
    return g.entry()


def cloth():
    """A folded length of cloth: three layers, plain weave on top, the folds darker."""
    g = Grid(0.02)
    for layer in range(3):
        y = layer
        g.box(0, y, 0, 14, y + 1, 10, cloth_tone)
        g.box(0, y, 0, 14, y + 1, 1, lambda x, yy, z: CLOTH_D)            # the fold line along the front
    g.box(0, 3, 0, 14, 4, 10, weave(CLOTH_L, CLOTH))   # top layer
    return g.entry()


def cloth_blanket():
    """A folded blanket tied with two leather straps."""
    g = Grid(0.02)
    g.box(0, 0, 0, 18, 5, 10, cloth_tone)
    g.box(0, 5, 0, 18, 6, 10, weave(CLOTH_L, CLOTH))
    for y in range(1, 5, 2):
        g.box(0, y, 0, 18, y + 1, 1, CLOTH_D)            # fold lines on the side
    for x in (4, 13):
        g.box(x, 0, -1, x + 1, 7, 11, lambda xx, y, z: STRAP if (y + z) % 3 else STRAP_D)
    g.clear(4, 0, -1, 5, 1, 11); g.clear(13, 0, -1, 14, 1, 11)   # the straps don't go through the ground
    return g.entry()


def cloth_tunic():
    """The tunic lying flat: body and short sleeves, a neck slit and a leather belt."""
    g = Grid(0.02)
    W, B = 18, 24                       # body width (x) and length (z)
    g.box(0, 0, 0, W, 2, B, cloth_tone)
    g.box(-6, 0, 0, 0, 2, 7, cloth_tone)        # sleeves
    g.box(W, 0, 0, W + 6, 2, 7, cloth_tone)
    g.box(-6, 0, 6, 0, 2, 7, CLOTH_D)           # sleeve hems
    g.box(W, 0, 6, W + 6, 2, 7, CLOTH_D)
    g.clear(7, 1, 0, 11, 2, 2)                  # neck opening
    g.box(8, 1, 2, 10, 2, 5, (82, 74, 62))      # the slit
    g.box(0, 2, 12, W, 3, 14, lambda x, y, z: STRAP if x % 5 else STRAP_D)   # belt
    g.box(8, 2, 11, 10, 3, 15, BONE)            # toggle
    g.box(0, 1, B - 1, W, 2, B, CLOTH_D)        # hem
    return g.entry()


def cloth_leggings():
    """Two legs lying side by side, a waistband with its tie."""
    g = Grid(0.02)
    g.box(0, 0, 0, 7, 2, 26, cloth_tone)
    g.box(9, 0, 0, 16, 2, 26, cloth_tone)
    g.box(0, 0, 0, 16, 2, 7, cloth_tone)        # the seat joins them
    g.box(0, 1, 0, 16, 2, 2, STRAP)             # waistband
    g.box(7, 1, 2, 9, 2, 5, STRAP_D)            # tie ends
    for x0 in (0, 9):
        g.box(x0, 1, 25, x0 + 7, 2, 26, CLOTH_D)   # cuffs
    return g.entry()


def cloth_cloak():
    """The cloak folded in half on the ground, its collar band and bone pin."""
    g = Grid(0.02)
    g.box(0, 0, 0, 20, 3, 16, cloth_tone)
    g.box(0, 3, 0, 20, 4, 16, weave(CLOTH, CLOTH_D))
    g.box(0, 3, 0, 20, 4, 2, STRAP)             # collar band
    g.box(15, 4, 0, 18, 5, 2, BONE)             # pin
    for y in range(3):
        g.box(0, y, 15, 20, y + 1, 16, CLOTH_D)    # the fold
    return g.entry()


def _bag(w, hgt, d, neck, toggle):
    g = Grid(0.01 if w < 14 else 0.02)
    def body(x, y, z):
        base = CLOTH if (y // 2 + x // 3) % 2 == 0 else CLOTH_D
        return shade(base, (h(x, y, z) % 7) - 3)
    g.box(0, 0, 0, w, hgt, d, body)
    for x, z in [(0, 0), (w - 1, 0), (0, d - 1), (w - 1, d - 1)]:
        g.clear(x, 0, z, x + 1, hgt, z + 1)
    m = (w - neck) // 2; mz = (d - neck) // 2
    g.box(1, hgt, 1, w - 1, hgt + 1, d - 1, body)                     # shoulder
    g.box(m - 1, hgt + 1, mz - 1, m + neck + 1, hgt + 3, mz + neck + 1, NECK)   # gathered neck
    g.box(m - 1, hgt + 1, mz - 1, m + neck + 1, hgt + 2, mz + neck + 1, STRAP)   # tie
    for x in (2, w - 3):
        g.box(x, 0, -1, x + 1, hgt, 0, STRAP_D)                       # cords down the front
    if toggle:
        g.box(w // 2, hgt + 3, d // 2, w // 2 + 1, hgt + 6, d // 2 + 1, WOOD)
    return g.entry()


def cloth_sack():
    return _bag(12, 14, 10, 6, False)


def cloth_pouch():
    return _bag(10, 9, 8, 4, True)


def warp_loom():
    """The loom frame lying flat (an empty frame, like racks on the ground):
    two uprights, the cloth beam with its squared ends, heddle bar and shed rod."""
    g = Grid(0.04)
    L, W = 46, 40                       # upright length (z), beam span (x)
    pole = lambda x, y, z: POLE if (x + z) % 5 else POLE_D
    for x in (2, W - 3):
        g.box(x, 0, 0, x + 1, 1, L, pole)                 # uprights
        g.box(x - 1, 0, -2, x + 2, 2, 1, POLE_D)          # squared caps
    g.box(0, 1, 1, W, 2, 2, pole)                         # cloth beam across the tops
    g.box(-1, 1, 0, 1, 2, 3, POLE_D); g.box(W - 1, 1, 0, W + 1, 2, 3, POLE_D)   # beam ends
    g.box(2, 1, 20, W - 2, 2, 21, PEELED)                 # heddle bar
    g.box(2, 1, 27, W - 2, 2, 28, PEELED)                 # shed rod
    for z in (1, 20, 27):
        for x in (2, W - 3):
            g.box(x, 1, z, x + 1, 2, z + 1, STRAP_D)      # lashings where they cross
    return g.entry()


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
    lashed on the foot, sticking forward (model +X, world +Z once HeldModels
    turns it) with its flat faces up and down and its edge across. Made from
    the ground model's haft and blade cells."""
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
    ys = sorted({k[1] for k in stone})
    for (x, y, z), col in stone.items():
        out[(x - bx0 + 2, top + 1 + (y - ys[0]), z)] = col   # forward from the knee, lying flat
    for (x, y, z), col in haft.items():
        if x >= bx0:
            out[(x - bx0 + 2, top - 1 + y, z)] = col          # the foot under the blade
    lash = (196, 164, 112)
    for dx in range(0, 3):
        for dz in range(min(k[2] for k in stone) + 1, max(k[2] for k in stone)):
            out[(dx, top + 1, dz)] = lash                       # the knee lashing
    g = Grid(step * scale)
    g.c = out
    e = g.entry(centre=False)
    v = e["v"]
    ys2 = [c[1] for c in e["c"]]; zs = [c[2] for c in e["c"]]
    e["o"] = [round(-1.5 * v, 4), round(-(max(ys2) + 1) * v * grip_frac, 4), round(-(max(zs) + 1) * v / 2, 4)]
    return e


def head_side(ground, item, stone_pred):
    """True when the stone head is at the +x end of the ground model."""
    xs = [((b[0] + b[3]) / 2) for b in ground[item] if stone_pred(b[6], b[7], b[8])]
    return sum(xs) / max(1, len(xs)) > 0


def is_stone(r, g, b):
    return abs(r - g) < 18 and abs(g - b) < 18 and r < 200 or (g > r and g > b)


def main():
    ground = json.load(open("assets/models/voxel_items.json"))
    out = {"_about": "Voxel cell models (VoxelItems merges these with voxelized.json): ground models of the spinning, weaving and cloth items, and held models (held.<id>) for the ground axe, adze and panning dish. Made by tools/items/items_voxel_extra.py (Kyle, 2026-12-19); regenerate, don't hand-edit."}
    for k, f in [("cloth", cloth), ("cloth_blanket", cloth_blanket), ("cloth_cloak", cloth_cloak),
                 ("cloth_leggings", cloth_leggings), ("cloth_pouch", cloth_pouch), ("cloth_sack", cloth_sack),
                 ("cloth_tunic", cloth_tunic), ("drop_spindle", drop_spindle), ("thread", thread),
                 ("warp_loom", warp_loom)]:
        out[k] = f()
    out["held.hafted_ground_axe"] = held_from_ground(ground, "hafted_ground_axe", 1.8, head_side(ground, "hafted_ground_axe", is_stone), 0.3)
    out["held.hafted_stone_adze"] = held_knee_adze(ground, "hafted_stone_adze", 1.4, 0.3)
    out["held.panning_dish"] = held_flat(ground, "panning_dish", 1.3, -0.05, 0.12)
    with open(OUT, "w") as f:
        f.write("{\n")
        keys = list(out)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(out[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    print("wrote", OUT, len(keys) - 1, "models")


if __name__ == "__main__":
    main()
