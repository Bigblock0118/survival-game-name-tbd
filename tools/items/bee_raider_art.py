"""Art for the hive raiders and Kyle's honeycomb plan (Block, 2026-12-21).

- Coats for the badger and the brown bear (assets/textures/entities/
  surface_coat_<species>.png): the fox's and wolf's 4-pixel-cell coats with
  their shading kept and the colours moved to the new animal's.
- Pelt icons (assets/textures/items/<id>.png) for the badger pelt chain (from
  the fox's, which is the same size of animal skin) and the bear's (from the
  wolf's), recoloured the same way; rawhide stays rawhide-coloured.
- Box models for those pelts lying on the ground, recoloured from the fox's
  and wolf's, and new voxel models for the honeycomb (a cut slab of comb, its
  hexagon cells capped pale gold, honey at the broken edges) and the brood
  comb (paler wax, tan capped brood and a few open cells with white grubs).
  Written to assets/models/voxel_items_more.json, one entry a line, which
  VoxelItems merges over voxel_items.json.
- Icons for the honeycomb and brood comb rendered from those models with
  tools/items/voxel_icons.py, in the look of the other voxel icons.

Run from the repository root: python3 tools/items/bee_raider_art.py
"""
import colorsys
import json
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402

ENT = "assets/textures/entities/"
ITEMS = "assets/textures/items/"
MORE = "assets/models/voxel_items_more.json"

# Target colours: [dark, mid, light] the source's shading is moved between.
BADGER = [(40, 38, 36), (128, 126, 120), (214, 212, 204)]
BEAR = [(44, 30, 20), (96, 66, 42), (150, 112, 76)]


def _lum(c):
    return 0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]


def _ramp(pal, t):
    t = max(0.0, min(1.0, t))
    if t < 0.5:
        a, b, k = pal[0], pal[1], t / 0.5
    else:
        a, b, k = pal[1], pal[2], (t - 0.5) / 0.5
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def _is_fur(c):
    """A fur colour (orange fox or grey wolf), not the pale skin or rawhide."""
    h, s, v = colorsys.rgb_to_hsv(c[0] / 255.0, c[1] / 255.0, c[2] / 255.0)
    return True if s > 0.25 else v < 0.62


def recolour_image(src, dst, pal, all_pixels=False):
    im = Image.open(src).convert("RGBA")
    px = im.load()
    lums = [_lum(px[x, y]) for y in range(im.height) for x in range(im.width) if px[x, y][3] > 0 and (all_pixels or _is_fur(px[x, y]))]
    if not lums:
        im.save(dst)
        return
    lo, hi = min(lums), max(lums)
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] == 0 or not (all_pixels or _is_fur(c)):
                continue
            t = (_lum(c) - lo) / max(1.0, hi - lo)
            r, g, b = _ramp(pal, t)
            px[x, y] = (r, g, b, c[3])
    im.save(dst)


def recolour_boxes(boxes, pal):
    cols = [tuple(b[6:9]) for b in boxes if _is_fur(tuple(b[6:9]))]
    if not cols:
        return boxes
    lo = min(_lum(c) for c in cols)
    hi = max(_lum(c) for c in cols)
    out = []
    for b in boxes:
        c = tuple(b[6:9])
        if _is_fur(c):
            c = _ramp(pal, (_lum(c) - lo) / max(1.0, hi - lo))
        out.append(list(b[:6]) + list(c))
    return out


# --- comb models -------------------------------------------------------------

WAX_CAP = (226, 190, 96)       # capped honey: pale gold wax
WAX_RIM = (196, 150, 58)       # the cell walls between caps
HONEY = (206, 128, 26)         # honey showing at the broken edges
HONEY_DARK = (170, 96, 18)
BROOD_WAX = (222, 204, 160)
BROOD_CAP = (176, 132, 78)     # capped brood: tan
GRUB = (246, 242, 226)


def _hex_role(x, z, cell=3):
    """Which part of a hexagon grid of `cell`-voxel cells a top voxel shows:
    0 = a cell's middle, 1 = its wall."""
    row = z // cell
    xo = x + (cell // 2 if row % 2 else 0)
    in_row = z % cell
    in_col = xo % cell
    if in_row == 0 or in_col == 0:
        return 1
    return 0


def comb_boxes(kind, v=0.008, nx=17, nz=12, ny=3, seed=3):
    """A cut piece of comb lying flat: nx x nz voxels across, ny deep, its
    top face a grid of hexagon cells; one edge broken away unevenly."""
    import random
    rnd = random.Random(seed)
    cells = {}
    for x in range(nx):
        for z in range(nz):
            # The broken edge: the far end crumbles away unevenly.
            if x > nx - 4 and rnd.random() < (x - (nx - 4)) * 0.3:
                continue
            for y in range(ny):
                top = y == ny - 1
                edge = x == 0 or z == 0 or z == nz - 1 or x >= nx - 3
                if kind == "honeycomb":
                    if top:
                        col = WAX_RIM if _hex_role(x, z) else WAX_CAP
                        if edge and rnd.random() < 0.35:
                            col = HONEY
                    else:
                        col = HONEY if (x + z + y) % 3 else HONEY_DARK
                else:
                    if top:
                        if _hex_role(x, z):
                            col = BROOD_WAX
                        else:
                            k = (x // 3 * 7 + z // 3 * 13) % 5
                            col = GRUB if k == 0 else BROOD_CAP
                    else:
                        col = BROOD_WAX
                cells[(x, y, z)] = col
    # one box per voxel (small model), centred, base at 0
    out = []
    ox = -nx * v / 2
    oz = -nz * v / 2
    for (x, y, z), c in sorted(cells.items()):
        out.append([round(ox + x * v, 4), round(y * v, 4), round(oz + z * v, 4),
                    round(ox + (x + 1) * v, 4), round((y + 1) * v, 4), round(oz + (z + 1) * v, 4)] + list(c))
    return out


def boxes_to_cells(boxes):
    """Box list (one box a voxel) -> voxel_icons' cell format, lying flat."""
    v = round(boxes[0][3] - boxes[0][0], 4)
    xs = [b[0] for b in boxes]; zs = [b[2] for b in boxes]
    mx, mz = min(xs), min(zs)
    c = []
    for b in boxes:
        c.append([round((b[0] - mx) / v), round(b[1] / v), round((b[2] - mz) / v)] + list(b[6:9]))
    return {"v": v, "o": [0.0, 0.0, 0.0], "c": c}


def main():
    tex = json.load(open("data/textures.json"))
    ground = json.load(open("assets/models/voxel_items.json"))
    # Coats.
    recolour_image(ENT + "surface_coat_fox.png", ENT + "surface_coat_badger.png", BADGER, True)
    recolour_image(ENT + "surface_coat_wolf.png", ENT + "surface_coat_bear.png", BEAR, True)
    more = {"_about": "Box models in voxel_items.json's format, merged over it by VoxelItems (one entry a line, so parallel branches don't conflict on that file's single line). Made by tools/items/bee_raider_art.py; regenerate, don't hand-edit."}
    for sp, src, pal in (("badger", "fox", BADGER), ("bear", "wolf", BEAR)):
        for suf in ("_pelt", "_pelt_scraped", "_pelt_brained", "_fur", "_rawhide"):
            s_id, d_id = src + suf, sp + suf
            s_png = ITEMS + tex["items"][s_id] + ".png"
            if suf == "_rawhide":
                Image.open(s_png).save(ITEMS + d_id + ".png")
                more[d_id] = ground[s_id]
            else:
                recolour_image(s_png, ITEMS + d_id + ".png", pal)
                more[d_id] = recolour_boxes(ground[s_id], pal)
    more["honeycomb"] = comb_boxes("honeycomb")
    more["brood_comb"] = comb_boxes("brood_comb", seed=5)
    more["brood_comb_roasted"] = [list(b[:6]) + [int(b[6] * 0.72), int(b[7] * 0.6), int(b[8] * 0.45)] for b in comb_boxes("brood_comb", seed=5)]
    for k in ("honeycomb", "brood_comb", "brood_comb_roasted"):
        img = voxel_icons.render(boxes_to_cells(more[k]), lay=False, pitch=math.radians(38))
        img.save(ITEMS + k + ".png")
    with open(MORE, "w") as f:
        f.write("{\n")
        keys = list(more)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(more[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    print("wrote", MORE, len(keys) - 1, "models")


if __name__ == "__main__":
    main()
