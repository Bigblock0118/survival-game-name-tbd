"""Turn Material Maker exports into the game's block faces (Block, 2026-12-28).

Material Maker 1.8 writes NAME_albedo.png and NAME_heightmap.png (and, for the
dry stone walls, NAME_orm.png whose blue channel is the stone mask) at 256 px.
This scales them to 64 px with a gentle sharpen and puts the height in the alpha
channel (255 the block's outer surface), the format the block shader reads.

It also packs clay or moss between the stones of each wall (joint_clay and
joint_moss), and lays the new dirt under the grass, forest floor, heath, trail
and packed earth sides, keeping the top fringe each of those already has,
the new peat under the bog moss side, and a lip of the new sinter crust over
dirt for the sinter sides.  The diagonal path drawings (*_diag) go to
the entity pictures beside OUT_DIR.

Export first (export.gd says how), then from the repository root:
  python3 -I tools/materials/pack.py EXPORT_DIR [OUT_DIR] [NAME...]
OUT_DIR defaults to assets/textures/blocks; names limit it to those graphs."""
import importlib.util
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
# The made faces (question 115401). The framed walls are built from these afterwards by
# tools/items/timber_frame_art.py --faces and tools/items/wood_frame_art.py, and the
# wood_* pictures that each wood tints by tools/items/wood_block_art.py.
BUILT = ["bark_panel", "beam_side", "beaver_dam_debris", "beaver_dam_side", "beaver_dam_side_b",
         "beaver_dam_top", "bough", "bough_end", "bracken_bed", "brick_wall_limewashed", "brick_wall_side",
         "brick_wall_top", "brush_fence_1", "brush_wall", "chimney_stone", "cloth_blanket_1", "cob",
         "cobble_paving", "cut_peat", "dark_stone_block", "daub", "down_bedroll_1", "fireclay_brick_side", "fireclay_brick_top", "heather_bed",
         "hurdle", "lime_plaster", "limewash", "log_block", "log_block_top", "log_wall", "log_wall_clay",
         "log_wall_moss", "log_wall_top", "loose_bricks", "mud_brick", "mud_brick_top", "planks", "pole_side",
         "post_side", "post_top", "rough_log_block", "rough_log_block_top", "slate_roof", "stone_block",
         "thatch", "thatch_end", "wattle", "woven_mat_1"]
# Bare metal on built pieces; the wear pass is for stone, wood and plaster, so it leaves this out.
METAL = ["wrought_iron"]
PATHS = ["%s_%d" % (k, i) for k in ("trail_earth", "packed_earth", "trodden_grass") for i in (1, 2)]
# Rock and ore (question 115401).
STONE = (["%s_%s" % (r, f) for r in ("sandstone", "shale", "slate", "basalt", "obsidian", "chalk") for f in ("top", "side", "rubble")]
         + ["%s_ore_%s" % (o, f) for o in ("copper", "grey_copper", "hematite", "limonite") for f in ("top", "side", "rubble")]
         + ["coal_top", "coal_side", "coal_rubble", "sandstone", "chert_rock", "chert_rubble", "granite_rubble",
            "limestone_rubble", "weathered_limestone", "weathered_limestone_2", "weathered_limestone_3",
            "weathered_limestone_4", "flint_band_side", "flint_band_side_b", "flint_band_side_c",
            "flint_band_side_d", "flint_band_top", "flint_band_top_b", "bog_iron", "salt_crust_1", "salt_crust_2",
            "sinter_crust_1", "sinter_crust_2", "sulphur_crust_1", "sulphur_crust_2", "sulphur_side_1",
            "sulphur_side_2", "speleothem", "bedrock"])
ROCKS = ["granite", "limestone", "sandstone", "shale", "slate", "basalt", "obsidian"]
# Made things look used (wear.py); natural ground and rock stay as their graphs draw them.
WORN = BUILT + ["plank_block", "plank_block_top"]
_spec = importlib.util.spec_from_file_location("wear", os.path.join(os.path.dirname(os.path.abspath(__file__)), "wear.py"))
wear_module = importlib.util.module_from_spec(_spec)   # by path: python3 -I leaves this folder off sys.path
_spec.loader.exec_module(wear_module)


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
    if name in WORN or name.startswith("dry_stone_"):
        arr[..., :3] = wear_module.wear(arr, name).round().astype(np.uint8)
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


def lipped(v):
    """A sinter block's side: the dirt wall under a ragged lip of the new crust, its stain running down."""
    dirt = np.asarray(Image.open(os.path.join(OUT, "dirt_%d.png" % v)).convert("RGBA"), float)
    crust = np.asarray(Image.open(os.path.join(OUT, "sinter_crust_%d.png" % v)).convert("RGBA"), float)
    yy, xx = np.mgrid[0:64, 0:64] + 0.5
    turn = xx * 2 * np.pi / 64
    edge = 12 + 1.8 * np.sin(3 * turn + v) + 1.3 * np.sin(7 * turn + 2 * v)
    edge = edge + 6 * np.clip(np.sin(5 * turn + 4 * v), 0, 1) ** 6      # a few drips
    share = np.clip(edge - yy + 0.5, 0, 1)[..., None]
    run = 14 + 16 * np.clip(0.5 + 0.5 * np.sin(4 * turn + v) * np.sin(9 * turn), 0, 1)
    stain = (np.clip(1 - (yy - edge) / run, 0, 1) ** 1.3 * 0.55)[..., None]
    new = dirt.copy()
    new[..., :3] = dirt[..., :3] * (1 - stain) + np.array((190.0, 168.0, 132.0)) * stain
    new[..., :3] = new[..., :3] * (1 - share) + crust[..., :3] * share
    below = (yy >= edge) & (yy < edge + 1.6)
    new[..., :3][below] *= np.array((0.66, 0.66, 0.7))
    new[..., 3] = np.maximum(dirt[..., 3], 255 * share[..., 0])
    Image.fromarray(new.round().astype(np.uint8), "RGBA").save(os.path.join(OUT, "sinter_side_%d.png" % v))


for name in FACES + GROUND + STONE + BUILT + METAL + PATHS:
    if wanted(name):
        save(name, picture(name, "albedo", "rgb"), height(name))
entities = os.path.join(os.path.dirname(os.path.normpath(OUT)), "entities")
for name in [n + "_diag" for n in PATHS]:
    if wanted(name):
        save(name, picture(name, "albedo", "rgb"), height(name), folder=entities if os.path.isdir(entities) else OUT)
walls()
if wanted("dirt_1") or wanted("peat_side"):
    sides()
for v in (1, 2):
    if wanted("sinter_crust_%d" % v):
        lipped(v)
