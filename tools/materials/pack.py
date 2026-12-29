"""Turn Material Maker exports into the game's block faces (Block, 2026-12-28).

Material Maker 1.8 writes NAME_albedo.png and NAME_heightmap.png (and, for the
dry stone walls, NAME_orm.png whose blue channel is the stone mask) at 256 px.
This scales them to 64 px with a gentle sharpen and puts the height in the alpha
channel (255 the block's outer surface), the format the block shader reads.

It also packs clay or moss between the stones of each wall (joint_clay and
joint_moss), and lays the new dirt under the grass, forest floor, heath, trail
and packed earth sides, keeping the top fringe each of those already has, and
the new peat under the bog moss side.  The diagonal path drawings (*_diag) go to
the entity pictures beside OUT_DIR.

Export first (export.gd says how), then from the repository root:
  python3 -I tools/materials/pack.py EXPORT_DIR [OUT_DIR] [NAME...]
OUT_DIR defaults to assets/textures/blocks; names limit it to those graphs."""
import os
import sys

import numpy as np
from PIL import Image

EXPORTS = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else "assets/textures/blocks"
ONLY = sys.argv[3:]

FACES = ["dirt_1", "dirt_2", "subsoil_1", "subsoil_2", "granite_1", "granite_2", "gravel",
         "limestone_top", "limestone_top_2", "limestone_side", "plank_block", "plank_block_top"]
# The natural ground (ground.py's families; question 115401).
GROUND = ["grass_top_1", "grass_top_2", "forest_floor_top_1", "forest_floor_top_2", "leaf_litter_1",
          "leaf_litter_2", "heath_top_1", "heath_top_2", "bog_moss_top_1", "bog_moss_top_2", "peat_top_1",
          "peat_top_2", "peat_side", "sand_1", "sand_2", "clay", "mud_top_1", "mud_top_2", "mud_side",
          "loose_dirt", "loose_subsoil", "loose_mud", "loose_clay", "loose_sand", "loose_gravel",
          "loose_bog_iron", "packed_gravel", "tilled_soil_1", "tilled_soil_2"]
PATHS = ["%s_%d" % (k, i) for k in ("trail_earth", "packed_earth", "trodden_grass") for i in (1, 2)]
ROCKS = ["granite", "limestone", "sandstone", "shale", "slate", "basalt", "obsidian"]


def picture(name, kind, mode):
    """An export as floats 0..1."""
    im = Image.open(os.path.join(EXPORTS, "%s_%s.png" % (name, kind)))
    a = np.asarray(im)
    top = 65535.0 if a.dtype != np.uint8 else 255.0
    a = a.astype(float) / top
    if mode == "rgb":
        return a[..., :3]
    return a[..., 0] if a.ndim == 3 else a


def height(name):
    """Material Maker writes depth (white is deep); this gives height back."""
    return 1.0 - picture(name, "heightmap", "l")


def down(a):
    s = a.shape[0] // 64
    return a.reshape(64, s, 64, s, *a.shape[2:]).mean((1, 3))


def blur(a, times=1):
    for _ in range(times):
        a = sum(np.roll(a, (dy, dx), (0, 1)) for dy in (-1, 0, 1) for dx in (-1, 0, 1)) / 9
    return a


def save(name, rgb, height, sharpen=0.3, folder=None):
    """rgb and height at 256 px, 0..1."""
    a = down(rgb) * 255.0
    a = a + sharpen * (a - blur(a))
    h = down(height) * 255.0
    arr = np.dstack([np.clip(a, 12, 243), np.clip(h, 40, 255)]).round().astype(np.uint8)
    Image.fromarray(arr, "RGBA").save(os.path.join(folder or OUT, name + ".png"))


def wanted(name):
    return not ONLY or name in ONLY


def walls():
    for rock in ROCKS:
        name = "dry_stone_" + rock
        if not wanted(name):
            continue
        rgb, h = picture(name, "albedo", "rgb"), height(name)
        stone = np.asarray(Image.open(os.path.join(EXPORTS, name + "_orm.png")).convert("RGB"), float)[..., 2] / 255.0
        save(name, rgb, h)
        for packing in ("clay", "moss"):
            joint = picture("joint_" + packing, "albedo", "rgb")
            jh = height("joint_" + packing)
            face = stone
            if packing == "moss":        # moss creeps over the edges where it grows thick
                near = np.clip(blur(1.0 - stone, 10) * 3.0, 0, 1)
                thick = np.clip((jh - 0.66) * 14.0, 0, 1)
                face = stone * (1.0 - 0.92 * near * thick)
            m = face[..., None]
            save("dry_stone_%s_%s" % (packing, rock), joint * (1 - m) + rgb * m, jh * (1 - face) + h * face)


def sides():
    """The blocks that are dirt under a fringe keep their fringe and take the new dirt."""
    dirt = np.asarray(Image.open(os.path.join(OUT, "dirt_1.png")).convert("RGBA"), float)
    yy, xx = np.mgrid[0:64, 0:64]
    wave = np.sin(xx * 2 * np.pi * 3 / 64) * 0.9 + np.sin(xx * 2 * np.pi * 7 / 64 + 1.7) * 0.7

    def under(name, depth, green, dirt=dirt):
        path = os.path.join(OUT, name + ".png")
        old = np.asarray(Image.open(path).convert("RGBA"), float)
        edge = depth + wave * 1.6
        if green:        # leaves and blades: a hard outline, some hanging further down
            g, r = old[..., 1], old[..., 0]
            share = ((yy < np.round(edge)) | ((g > r * 1.02) & (yy < 30))).astype(float)
        else:            # litter and trodden caps fade into the dirt
            share = np.clip((edge + 2.0 - yy) / 4.0, 0, 1)
        new = dirt.copy()
        new[..., :3] = new[..., :3] * (1 - share[..., None]) + old[..., :3] * share[..., None]
        new[..., 3] = np.maximum(new[..., 3], 255 * share)
        if green:        # a soft shadow under the fringe
            keep = share > 0.5
            below = np.roll(keep & ~np.roll(keep, -1, 0), 1, 0) & ~keep
            new[..., :3][below] *= np.array((0.86, 0.87, 0.91))
        Image.fromarray(new.round().astype(np.uint8), "RGBA").save(path)

    if wanted("dirt_1"):
        under("grass_side", 8, True)
        under("forest_floor_side", 5, False)
        under("heath_side", 15, True)
        for n in ("1", "2"):
            under("trail_earth_side_" + n, 14, False)
            under("packed_earth_side_" + n, 14, False)
    if wanted("peat_side"):
        under("bog_moss_side", 9, True, np.asarray(Image.open(os.path.join(OUT, "peat_side.png")).convert("RGBA"), float))


for name in FACES + GROUND + PATHS:
    if wanted(name):
        save(name, picture(name, "albedo", "rgb"), height(name))
entities = os.path.join(os.path.dirname(os.path.normpath(OUT)), "entities")
for name in [n + "_diag" for n in PATHS]:
    if wanted(name):
        save(name, picture(name, "albedo", "rgb"), height(name), folder=entities if os.path.isdir(entities) else OUT)
walls()
if wanted("dirt_1") or wanted("peat_side"):
    sides()
