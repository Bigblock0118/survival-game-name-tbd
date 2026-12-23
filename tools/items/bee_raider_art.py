"""Art for the hive raiders and Kyle's honeycomb plan (Block, 2026-12-21).

- Coats for the badger and the brown bear (assets/textures/entities/
  surface_coat_<species>.png): the fox's and wolf's 4-pixel-cell coats with
  their shading kept and the colours moved to the new animal's.
- Pelt icons (assets/textures/items/<id>.png) for the badger pelt chain (from
  the fox's, which is the same size of animal skin) and the bear's (from the
  wolf's), recoloured the same way; rawhide stays rawhide-coloured.
- Box models for those pelts lying on the ground, recoloured from the fox's
  and wolf's, and voxel models for the honeycomb (a cut piece of comb, its
  hexagon cells sunk between raised wax walls, most capped, some open on
  honey, honey running from the broken edge; redrawn for Kyle, 2026-12-23)
  and the brood comb (paler wax, tan capped brood, white grubs in open cells
  and a few cells of pollen).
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
import random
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
# Redrawn at Kyle's ask (2026-12-23): true hexagon cells with raised pale wax
# walls round sunk capped cells, some cells open on glossy honey, the cut sides
# showing the honey-filled tubes and the midrib, an uneven broken edge and
# honey running from it. The brood comb has capped brood, grubs in open cells
# and cells of pollen.

WALL = (242, 216, 134)      # fresh wax cell walls, light
CAP = (206, 150, 46)        # capped honey, sunk between walls
CAP2 = (196, 140, 40)
OPEN = (196, 110, 18)       # open cell, honey showing
OPEN_HI = (232, 156, 44)    # its glint
HONEY = (188, 104, 16)      # honey in the cut tubes
HONEY_DARK = (150, 76, 10)
MIDRIB = (238, 214, 140)
BROOD_WALL = (228, 210, 162)
BROOD_CAP = (184, 138, 76)
BROOD_CAP2 = (166, 120, 62)
CAP_HI = (222, 170, 62)
BROOD_CAP_HI = (198, 154, 92)
GRUB = (248, 244, 230)
POLLEN = [(232, 168, 40), (214, 120, 34), (196, 172, 60), (170, 92, 40)]


WALL_T = 0.8


def hex_cell(x, z, s):
    """Nearest centre on a hex lattice of spacing s (rows s*0.866 apart,
    every other row shifted s/2); returns (id, d1, d2)."""
    rh = s * math.sqrt(3) / 2
    best = []
    r0 = int(z // rh)
    for r in range(r0 - 1, r0 + 3):
        off = s / 2 if r % 2 else 0
        c0 = int((x - off) // s)
        for c in range(c0 - 1, c0 + 3):
            cx = c * s + off
            cz = r * rh
            best.append(((cx - x) ** 2 + (cz - z) ** 2, (c, r)))
    best.sort()
    return best[0][1], math.sqrt(best[0][0]), math.sqrt(best[1][0])


def comb_boxes(kind, v=0.0042, nx=33, nz=24, ny=6, s=6.2, seed=3):
    rnd = random.Random(seed)
    # outline: a cut left side and near side straight, the far right broken away
    broken = {}
    for z in range(nz):
        broken[z] = nx - 1 - int(abs(math.sin(z * 0.9 + seed)) * 3 + rnd.random() * 2.2)
    far = {}
    for x in range(nx):
        far[x] = nz - 1 - (1 if rnd.random() < 0.25 else 0) - (1 if x > nx * 0.7 and rnd.random() < 0.5 else 0)
    cells = {}
    open_cells = set()
    kinds = {}
    for x in range(nx):
        for z in range(nz):
            if x > broken[z] or z > far[x]:
                continue
            cid, d1, d2 = hex_cell(x + 0.5, z + 0.5, s)
            wall = (d2 - d1) < WALL_T
            if cid not in kinds:
                k = rnd.random()
                kinds[cid] = k
            k = kinds[cid]
            edge = x >= broken[z] - 1 or z >= far[x]
            for y in range(ny + 1):
                top = y == ny
                if top and not wall:
                    continue  # cells are sunk: walls stand one voxel proud
                side = x == 0 or z == 0 or x == broken[z] or z == far[x]
                if kind == "honeycomb":
                    if top:
                        col = WALL
                    elif y == ny - 1 and not wall:
                        if k < 0.16 or (edge and k < 0.5):
                            col = OPEN_HI if d1 < 0.8 else OPEN
                        else:
                            col = CAP_HI if d1 < 1.3 else (CAP if (x * 7 + z * 3) % 5 else CAP2)
                    elif side:
                        if y == ny // 2 - 1:
                            col = MIDRIB
                        elif wall:
                            col = WALL
                        else:
                            col = HONEY if (y + x + z) % 4 else HONEY_DARK
                    else:
                        col = HONEY
                else:
                    if top:
                        col = BROOD_WALL
                    elif y == ny - 1 and not wall:
                        if k < 0.12:
                            col = GRUB if d1 < 1.5 else (196, 170, 120)
                        elif k < 0.24:
                            col = POLLEN[int(k * 100) % 4]
                        else:
                            col = BROOD_CAP_HI if d1 < 1.3 else (BROOD_CAP if (x * 7 + z * 3) % 5 else BROOD_CAP2)
                    elif side:
                        col = MIDRIB if y == ny // 2 - 1 else (BROOD_WALL if wall else (210, 186, 140))
                    else:
                        col = BROOD_WALL
                cells[(x, y, z)] = col
    if kind == "honeycomb":
        # honey running down the broken edge and pooling on the ground
        for z in (nz // 2 - 2, nz // 2 - 1, nz // 2 + 3):
            x = broken[z] + 1
            for y in range(0, ny - (0 if z != nz // 2 + 3 else 2)):
                cells[(x, y, z)] = OPEN if y else HONEY_DARK
        for z in range(nz // 2 - 3, nz // 2 + 1):
            cells[(broken[z] + 2, 0, z)] = OPEN
        cells[(broken[nz // 2 - 2] + 3, 0, nz // 2 - 2)] = OPEN_HI
    # drop voxels hidden on every side, to keep the box count down
    keep = {}
    for p, c in cells.items():
        x, y, z = p
        if all((x + dx, y + dy, z + dz) in cells for dx, dy, dz in
               ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1))):
            continue  # nobody sees it (the bottom lies on the ground)
        keep[p] = c
    out = []
    ox = -nx * v / 2
    oz = -nz * v / 2
    for (x, y, z), c in sorted(keep.items()):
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
