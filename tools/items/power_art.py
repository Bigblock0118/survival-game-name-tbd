"""Voxel art for mechanical power: shafts, gear boxes, belt pulleys and rope belts, and
the machines they drive (Block, 2026-12-21; questions 1520-1523).

One source for every look, in the same blocky style as the mills (tools/items/mill_art.py,
whose Grid and helpers this reuses):
- The full-size placed models, part by part, as cells (assets/models/power_models.json,
  read by DriveViews): each part about its pivot, so the game only turns or lifts a node.
  Still parts (bearings, frames, cases) cast shadows; moving ones (the shaft, the cog,
  the pulley wheel, the cams, the stamps, the drum's wheel, the jack's whirls) don't.
- The items lying on the ground (assets/models/voxel_items_power.json, merged by VoxelItems)
  and their icons (assets/textures/items/<id>.png).
- A preview sheet when asked (--preview DIR).

Local axes: a shaft or pulley lies along +X; a machine's drive comes in along X; a rope
walk's walk runs along +Z from the jack.

Run from the repository root: python3 tools/items/power_art.py [--preview DIR]
"""
import json
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402
from mill_art import (Grid, PLANK, PLANK_D, POST, AXLE, STONE, STONE_D, GRAIN,  # noqa: E402
                      part_entry, merge_cells, centred, toned, pick)

SHAFT_Y = 0.5   # survival.json power.shaft_m
ROPE = [(176, 150, 102), (166, 141, 95), (184, 158, 108)]
IRON_D = [(84, 74, 64)]
STRAW = [(206, 184, 118), (196, 174, 108)]


def bearings(g=None):
    """Two low trestles holding the shaft's ends, a greased block on each
    (drawn into `g` when given, at its cell size)."""
    g = g if g is not None else Grid()
    for x in (-0.4, 0.3):
        g.box((x, 0.0, -0.2), (x + 0.1, 0.1, 0.2), POST)            # foot
        g.box((x, 0.1, -0.05), (x + 0.1, SHAFT_Y - 0.1, 0.05), POST)  # leg
        g.box((x - 0.02, SHAFT_Y - 0.12, -0.12), (x + 0.12, SHAFT_Y - 0.06, 0.12), PLANK_D)  # bearing block
    return g


def shaft_rod():
    """A metre of eight-sided shaft about its centre line, with a pegged mark
    so its turning shows."""
    g = Grid()
    g.box((-0.5, -0.08, -0.08), (0.5, 0.08, 0.08), AXLE)
    g.box((-0.05, 0.08, -0.03), (0.05, 0.12, 0.03), PLANK)
    return g


# Block, question 1733 (b): metal shafts and gears sooner, in cast copper.
# A copper shaft is a slimmer cast rod with thicker journals at the bearings
# and a raised band (so its turning shows); a copper gear box keeps the
# wooden frame round a cast copper cog wheel and pinion.
CU = [(186, 112, 62), (176, 104, 56), (194, 120, 68)]
CU_L = [(222, 164, 108), (214, 156, 100)]   # filed bright: a copper clutch's sliding half
CU_LD = [(196, 136, 84)]
CU_D = [(146, 84, 46)]
# The drawn stock and what it makes (Block, question 1904): each is drawn in
# its metal's own colour, on the ground and in the inventory.
METAL_ITEMS = ("copper_bar", "copper_sheet", "copper_nails", "copper_rivets", "copper_wire", "copper_pot", "copper_hinge_straps")
# The filed-bright CU_L is a shade too yellow to be recoloured
# (StoneLooks.COPPER_RG), so on these it is drawn a little redder.
CU_L_RED = {CU_L[0]: (222, 156, 100), CU_L[1]: (214, 150, 96)}


def recolourable(rgb):
    return CU_L_RED.get(tuple(rgb), rgb)


def copper_shaft_rod():
    """A metre of cast copper shaft about its centre line, finer cells."""
    g = Grid(0.05)
    g.box((-0.5, -0.05, -0.05), (0.5, 0.05, 0.05), CU)
    for x in (-0.4, 0.3):   # the journals in the bearings
        g.box((x - 0.025, -0.075, -0.075), (x + 0.125, 0.075, 0.075), CU_D)
    g.box((-0.05, -0.075, -0.075), (0.05, 0.075, 0.075), CU_D)        # a cast band
    g.box((-0.025, 0.075, -0.025), (0.025, 0.1, 0.025), CU)           # its mark
    return g


def copper_gear_cog():
    """A cast copper cog wheel lying flat about its hub (origin), turning
    about Y: a web with four spokes, a rim with cast teeth, the pinion's
    staves on its axle."""
    g = Grid(0.05)
    r = 0.28
    n = int(math.ceil(r / 0.05)) + 1
    for i in range(-n, n):
        for k in range(-n, n):
            x, z = (i + 0.5) * 0.05, (k + 0.5) * 0.05
            d = math.hypot(x, z)
            spoke = abs(x) < 0.03 or abs(z) < 0.03
            if r - 0.06 <= d <= r or d <= 0.08 or (spoke and d <= r):
                g.put_pt((x, -0.025, z), CU_D if d > r - 0.03 else CU)
    for m in range(16):   # the teeth standing up round the rim
        t = math.radians(m * 22.5)
        g.box((r * math.cos(t) - 0.025, 0.0, r * math.sin(t) - 0.025), (r * math.cos(t) + 0.025, 0.075, r * math.sin(t) + 0.025), CU)
    g.box((-0.04, -0.25, -0.04), (0.04, 0.3, 0.04), CU_D)              # the axle
    for m in range(6):   # the pinion's staves
        t = math.radians(m * 60)
        g.box((0.1 * math.cos(t) - 0.02, 0.12, 0.1 * math.sin(t) - 0.02), (0.1 * math.cos(t) + 0.02, 0.27, 0.1 * math.sin(t) + 0.02), CU)
    return g


def gear_frame():
    """The square frame of a gear box, open so the cogs show, with a stub
    shaft out of each side."""
    g = Grid()
    for x in (-0.45, 0.35):
        for z in (-0.45, 0.35):
            g.box((x, 0.0, z), (x + 0.1, 0.95, z + 0.1), POST)
    for y in (0.0, 0.85):
        g.box((-0.45, y, -0.45), (0.45, y + 0.1, -0.35), PLANK_D)
        g.box((-0.45, y, 0.35), (0.45, y + 0.1, 0.45), PLANK_D)
        g.box((-0.45, y, -0.45), (-0.35, y + 0.1, 0.45), PLANK_D)
        g.box((0.35, y, -0.45), (0.45, y + 0.1, 0.45), PLANK_D)
    for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):   # stub shafts out to the sides
        a = (d[0] * 0.3, SHAFT_Y, d[1] * 0.3)
        b = (d[0] * 0.5, SHAFT_Y, d[1] * 0.5)
        g.rod(a, b, 0.07, AXLE)
    return g


def gear_cog():
    """The cog wheel lying flat about its hub (origin), turning about Y, with
    pegged cogs standing up round its rim and the lantern pinion's staves."""
    g = Grid()
    r = 0.3
    for i in range(-4, 4):
        for k in range(-4, 4):
            x, z = (i + 0.5) * 0.1, (k + 0.5) * 0.1
            if math.hypot(x, z) <= r:
                g.put_pt((x, -0.05, z), PLANK)
    for n in range(10):
        t = math.radians(n * 36)
        g.put_pt((r * math.cos(t), 0.05, r * math.sin(t)), PLANK_D)
    g.rod((0, -0.25, 0), (0, 0.3, 0), 0.05, AXLE)
    return g


def pulley_wheel(wheel=None, rim=None, axle=None):
    """A grooved wheel on a short shaft about its hub (origin), turning about
    the X axis (copper colours for the cast copper pulley)."""
    wheel, rim, axle = wheel or PLANK, rim or PLANK_D, axle or AXLE
    g = Grid()
    r = 0.3
    for x in (-0.1, 0.0):
        for j in range(-4, 4):
            for k in range(-4, 4):
                y, z = (j + 0.5) * 0.1, (k + 0.5) * 0.1
                d = math.hypot(y, z)
                if d <= r and not (x == -0.1 and d > r - 0.1 and False):
                    g.put_pt((x + 0.05, y, z), wheel if d < r - 0.08 else rim)
    g.box((-0.5, -0.06, -0.06), (0.5, 0.06, 0.06), axle)
    return g


def rope_segment():
    """A metre of rope along +Z from the origin (a belt strand or a strand on
    the walk; the view stretches it to length)."""
    g = Grid()
    g.box((-0.03, -0.03, 0.0), (0.03, 0.03, 1.0), ROPE)
    return g


# --- clutch -------------------------------------------------------------------
# Block, question 1473: a mill grinding takes all its power, so a clutch is
# needed to send it down the shafts. A dog clutch: two shaft halves whose
# facing ends are cut into dogs, a collar slid along by a forked lever.

# Drawn in finer cells, so the dogs read (Block, 2026-12-21: "Clutch
# visually isn't detailed enough to tell what it is doing"), and the faces in
# 2.5 cm cells so they come out round (Block, 2026-12-21: "Give the clutch
# face a rounder surface and make it connect and disconnect clearly"). The
# driving half ends in a round reddish flange whose face carries four curved
# dogs, ring segments with rounded tips; the sliding half is a pale flange
# with four dogs set between them, on a hub with an iron-ringed groove, keyed
# to the driven shaft. Thrown out, the sliding half stands back and a clear
# gap opens between the two rings of dogs; the driven shaft and the pale
# half stop while the red half keeps turning (DriveViews).

CV = 0.05                       # cell size of the clutch's frame and lever
FV = 0.025                      # and of its two faces and the shafts they ride on
GAP_X = -0.12                   # where the two rings of dogs meet, along the shaft
COLLAR_IN = 0.0                 # the sliding half's offset, thrown in (dogs meshed)
COLLAR_OUT = 0.2                # and thrown out (slid back, a gap between the dogs)
LEVER_AT = (0.105, 0.08, 0.34)  # the lever's pivot pin on its foot (local)
LEVER_TILT = 0.24               # radians the lever leans either way (DriveViews.LEVER_TILT)
LEATHER = [(150, 96, 60)]
IRON = [(70, 66, 62), (78, 74, 70)]
WOOD_L = [(196, 166, 118), (188, 158, 110)]   # the sliding half, pale so the two halves part clearly
WOOD_LD = [(168, 138, 94)]                    # its rim and dog tips
WOOD_R = [(150, 84, 50), (142, 78, 46)]       # the driving half, reddish
WOOD_RD = [(120, 64, 38)]                     # its rim and dog tips
FLANGE_R = 0.19
DOG_IN, DOG_OUT = 0.06, 0.175   # the dogs' inner and outer radius
DOG_DEG = 40                    # how far round each dog reaches
DOG_L = 0.075                   # how far a dog stands out of its face
SHAFT_R = 0.05                  # the clutch's round shafts


def _round(g, x0, x1, r, col, rim=None, r0=0.0):
    """A round disc (or ring from r0) across the shaft (YZ) from x0 to x1,
    radius r, its outer cell in `rim`."""
    n = int(math.ceil(r / g.v)) + 1
    for j in range(-n, n):
        for k in range(-n, n):
            y, z = (j + 0.5) * g.v, (k + 0.5) * g.v
            d = math.hypot(y, z)
            if r0 <= d <= r:
                g.box((x0, y - g.v * 0.5, z - g.v * 0.5), (x1, y + g.v * 0.5, z + g.v * 0.5), rim if rim and d > r - g.v else col)


def _dogs(g, x0, x1, start_deg, col, tip):
    """Four curved dogs round the shaft standing from x0 (the face) to x1,
    the first centred at start_deg: ring segments whose last cells, at the
    tip, narrow and round off, in `tip`."""
    n = int(math.ceil(DOG_OUT / g.v)) + 1
    steps = max(1, int(round(abs(x1 - x0) / g.v)))
    sgn = 1 if x1 > x0 else -1
    for s in range(steps):
        xa, xb = x0 + sgn * s * g.v, x0 + sgn * (s + 1) * g.v
        last = s >= steps - 1
        half = DOG_DEG * 0.5 - (5 if last else 0)
        r0, r1 = (DOG_IN + 0.012, DOG_OUT - 0.012) if last else (DOG_IN, DOG_OUT)
        for j in range(-n, n):
            for k in range(-n, n):
                y, z = (j + 0.5) * g.v, (k + 0.5) * g.v
                d = math.hypot(y, z)
                if not r0 <= d <= r1:
                    continue
                a = math.degrees(math.atan2(y, z))
                for m in range(4):
                    da = (a - (start_deg + m * 90) + 180) % 360 - 180
                    if abs(da) <= half:
                        g.box((min(xa, xb), y - g.v * 0.5, z - g.v * 0.5), (max(xa, xb), y + g.v * 0.5, z + g.v * 0.5), tip if last else col)


def clutch_frame():
    """The bearings, and a foot beside the shaft with cheeks and a pin for the lever."""
    g = bearings(Grid(CV))
    px, py, pz = LEVER_AT
    g.box((px - 0.15, 0.0, pz - 0.1), (px + 0.15, 0.05, pz + 0.1), POST)                # the foot
    for dz in (-0.075, 0.075):
        g.box((px - 0.05, 0.05, pz + dz - 0.025), (px + 0.05, py + 0.05, pz + dz + 0.025), PLANK_D)   # the cheeks
    g.box((px - 0.025, py - 0.025, pz - 0.1), (px + 0.025, py + 0.025, pz + 0.1), IRON)    # the pin
    return g


def clutch_rod(col=None, rim=None, axle=None):
    """The driving half about the shaft's centre line (along X): its shaft
    up to the meeting point, a hub, the round reddish flange and its four
    curved dogs reaching to the meeting point."""
    col, rim, axle = col or WOOD_R, rim or WOOD_RD, axle or AXLE
    g = Grid(FV)
    _round(g, -0.5, GAP_X - DOG_L, SHAFT_R, axle)
    _round(g, GAP_X - 0.24, GAP_X - 0.12, 0.09, col, rim)            # the hub
    _round(g, GAP_X - 0.125, GAP_X - DOG_L, FLANGE_R, col, rim)      # the flange
    _dogs(g, GAP_X - DOG_L, GAP_X, 0, col, rim)
    return g


def clutch_shaft(axle=None):
    """The driven shaft from the meeting point on (origin on the shaft's
    centre line): it turns with the sliding half, which rides along it."""
    g = Grid(FV)
    _round(g, GAP_X - DOG_L, 0.5, SHAFT_R, axle or AXLE)
    return g


def clutch_collar(col=None, rim=None):
    """The sliding half about the meeting point (origin at GAP_X on the shaft):
    four pale curved dogs pointing back between the driving half's, its round
    flange, and a hub with an iron-ringed groove the lever's fork rides in."""
    col, rim = col or WOOD_L, rim or WOOD_LD
    g = Grid(FV)
    _dogs(g, 0.0, -DOG_L, 45, col, rim)
    _round(g, 0.0, 0.05, FLANGE_R, col, rim)
    _round(g, 0.05, 0.2, 0.1, col, r0=SHAFT_R)
    _round(g, 0.1, 0.15, 0.115, IRON, r0=SHAFT_R)                        # the groove's iron ring
    return g


def clutch_lever():
    """The lever about its pivot pin (origin), standing up, leaning about Z: a
    leather-bound grip up top, and an arm at shaft height ending in an iron
    fork whose two prongs ride in the sliding half's groove."""
    g = Grid(CV)
    g.box((-0.025, -0.05, -0.025), (0.025, 0.95, 0.025), POST)        # the lever
    g.box((-0.04, 0.8, -0.04), (0.04, 0.97, 0.04), LEATHER)            # its grip
    arm = SHAFT_Y - LEVER_AT[1]
    zc = -LEVER_AT[2]                                                  # the shaft's centre, from the pivot
    g.box((-0.025, arm - 0.025, zc + 0.2), (0.025, arm + 0.025, 0.0), POST)   # the arm in toward the shaft
    g.box((-0.025, arm - 0.1, zc + 0.2), (0.025, arm + 0.1, zc + 0.25), IRON)   # the fork's crosshead
    for sy in (1, -1):   # its two prongs, into the groove either side of the shaft's top and bottom
        g.box((-0.025, arm + sy * 0.075 - 0.025, zc + 0.1), (0.025, arm + sy * 0.075 + 0.025, zc + 0.2), IRON)
    return g


# --- saw mill -----------------------------------------------------------------
# Block, question 1473: a water-powered saw for planks. A sash saw: a crank on
# the drive's shaft drives a pitman rod that works a wooden sash frame up and
# down between two tall posts; a copper blade stands in the sash, and the raw
# timber rides through it on a carriage, coming out as planks. Drawn in 5 cm
# cells so the crank, the blade's teeth and the kerf read.

SV = 0.05
COPPER = [(184, 115, 64), (172, 106, 58)]
COPPER_D = [(140, 82, 46)]
BARK = [(104, 82, 60), (96, 75, 54)]
SAPWOOD = [(206, 176, 126), (198, 168, 118)]
SAW_CARRIAGE_Y = 0.9            # top of the carriage the timber rides on
SAW_SASH_Y = 0.72               # the sash's bottom rail at mid stroke
SAW_STROKE = 0.15               # how far the sash travels, top to bottom
LOG_R = 0.17


def saw_frame():
    """Two tall posts either side of the blade's line with a head beam, guide
    cleats the sash slides in, the carriage's rails along Z on short legs, and
    bearings for the crank's shaft (along X, at shaft height)."""
    g = Grid(SV)
    for x in (-0.5, 0.4):
        g.box((x, 0.0, -0.1), (x + 0.1, 2.3, 0.1), POST)                       # the posts
        g.box((x - 0.05, 0.0, -0.3), (x + 0.15, 0.1, 0.3), POST)               # their feet
        g.box((x + (0.1 if x < 0 else -0.05), 0.65, -0.1), (x + (0.15 if x < 0 else 0.0), 2.1, -0.05), PLANK_D)   # guide cleats
        g.box((x + (0.1 if x < 0 else -0.05), 0.65, 0.05), (x + (0.15 if x < 0 else 0.0), 2.1, 0.1), PLANK_D)
    g.box((-0.5, 2.2, -0.1), (0.5, 2.35, 0.1), PLANK_D)                         # the head beam
    for x in (-0.25, 0.2):   # the carriage rails along Z, on legs
        g.box((x, SAW_CARRIAGE_Y - 0.1, -0.5), (x + 0.05, SAW_CARRIAGE_Y - 0.05, 0.5), PLANK_D)
        for z in (-0.45, 0.4):
            g.box((x, 0.0, z), (x + 0.05, SAW_CARRIAGE_Y - 0.1, z + 0.05), POST)
    for x in (-0.4, 0.3):   # the crank shaft's bearings
        g.box((x, 0.0, -0.15), (x + 0.1, SHAFT_Y - 0.1, -0.05), POST)
        g.box((x, 0.0, 0.05), (x + 0.1, SHAFT_Y - 0.1, 0.15), POST)
        g.box((x - 0.02, SHAFT_Y - 0.12, -0.15), (x + 0.12, SHAFT_Y - 0.06, 0.15), PLANK_D)
    return g


def saw_crank():
    """The crank's shaft about its centre line (along X), a round crank disc
    in the middle with its iron pin off centre (origin on the shaft)."""
    g = Grid(SV)
    g.box((-0.5, -0.05, -0.05), (0.5, 0.05, 0.05), AXLE)
    r = 0.16
    n = int(math.ceil(r / SV)) + 1
    for j in range(-n, n):
        for k in range(-n, n):
            y, z = (j + 0.5) * SV, (k + 0.5) * SV
            d = math.hypot(y, z)
            if d <= r:
                g.box((-0.1, y - SV * 0.5, z - SV * 0.5), (-0.05, y + SV * 0.5, z + SV * 0.5), PLANK_D if d > r - SV else SAPWOOD)
    g.box((-0.05, SAW_STROKE * 0.5 - 0.025, -0.025), (0.05, SAW_STROKE * 0.5 + 0.025, 0.025), IRON)   # the crank pin
    return g


def saw_sash():
    """The sash about its bottom rail's middle (origin), at mid stroke: two
    stiles in the posts' guides, bottom and top rails round the carriage and
    the timber, the copper blade standing between them with its teeth toward
    the timber coming in (-Z), and the pitman rod down to the crank pin."""
    g = Grid(SV)
    for x in (-0.35, 0.3):
        g.box((x, 0.0, -0.05), (x + 0.05, 1.3, 0.05), PLANK)                    # the stiles
    g.box((-0.35, 0.0, -0.05), (0.35, 0.08, 0.05), PLANK_D)                     # bottom rail
    g.box((-0.35, 1.22, -0.05), (0.35, 1.3, 0.05), PLANK_D)                     # top rail
    g.box((-0.025, 0.08, -0.05), (0.025, 1.22, 0.05), COPPER)                   # the blade
    for y in range(4, 24):   # its teeth
        if y % 2 == 0:
            g.box((-0.025, y * SV, -0.1), (0.025, y * SV + SV, -0.05), COPPER_D)
    g.box((-0.025, 0.06, -0.06), (0.025, 0.1, 0.06), IRON)                      # the blade's iron buckles
    g.box((-0.025, 1.2, -0.06), (0.025, 1.24, 0.06), IRON)
    g.box((-0.05, -(SAW_SASH_Y - SHAFT_Y), -0.025), (0.0, 0.0, 0.025), SAPWOOD)   # the pitman rod, down to the crank pin
    return g


def saw_log(cut):
    """Raw timber lying along Z on the carriage (origin on its underside's
    middle), sawn through from its far end (+Z) back to `cut` metres along
    it: the kerf open there, and a board falling away from the sawn side."""
    g = Grid(SV)
    n = int(math.ceil(LOG_R / SV)) + 1
    for j in range(-n, n):
        for k in range(-n, n):
            x, y = (j + 0.5) * SV, (k + 0.5) * SV
            d = math.hypot(x, y)
            if d <= LOG_R:
                g.box((x - SV * 0.5, LOG_R + y - SV * 0.5, -0.7), (x + SV * 0.5, LOG_R + y + SV * 0.5, 0.7), BARK if d > LOG_R - SV else SAPWOOD)
    g.clear((0.0, 0.0, cut), (0.05, 2 * LOG_R + 0.05, 0.7))                    # the kerf, a cell wide
    for z0 in (-0.7, 0.65):   # end grain: rings
        for j in range(-n, n):
            for k in range(-n, n):
                x, y = (j + 0.5) * SV, (k + 0.5) * SV
                d = math.hypot(x, y)
                if d <= LOG_R - SV and not (z0 > 0 and 0.0 < x < 0.05):
                    g.box((x - SV * 0.5, LOG_R + y - SV * 0.5, z0), (x + SV * 0.5, LOG_R + y + SV * 0.5, z0 + 0.05), PLANK_D if int(d / SV) % 2 else SAPWOOD)
    return g


# --- bellows -------------------------------------------------------------------
# Block, question 1473: bellows for furnaces, worked by mill power. Two big
# leather bellows side by side on a bench, their nozzles joined into one
# pipe that blows into the fire beside it (+Z); a cam shaft on two posts
# above their back ends lifts each top board in turn (half a turn apart) and
# lets it fall, so the blast never stops.

BV = 0.05
LEATHER_B = [(128, 84, 52), (120, 78, 48), (136, 90, 56)]
BELLOWS_X = (-0.22, 0.22)       # the two bellows' centre lines
BELLOWS_CAM_Y = 1.15            # the cam shaft
BELLOWS_TOP_Y = 0.62            # a top board's underside at mid stroke
BELLOWS_STROKE = 0.16


def _taper(z):
    """A bellows board's half width at z: broad at the back, narrow at the nozzle."""
    return 0.06 + 0.13 * (0.25 - z) / 0.6


def bellows_frame():
    """The bench, the two pear-shaped bottom boards, pleated leather sides
    up to the top boards at mid stroke, the iron nozzles into one clay pipe
    toward +Z, and two posts with bearings for the cam shaft."""
    g = Grid(BV)
    for x in (-0.45, 0.4):
        for z in (-0.4, 0.35):
            g.box((x, 0.0, z), (x + 0.05, 0.35, z + 0.05), POST)                 # bench legs
    g.box((-0.45, 0.35, -0.4), (0.45, 0.4, 0.4), PLANK_D)                         # bench top
    for cx in BELLOWS_X:
        for k in range(12):
            z0 = -0.35 + k * 0.05
            w = _taper(z0 + 0.025)
            g.box((cx - w, 0.4, z0), (cx + w, 0.45, z0 + 0.05), PLANK)            # bottom board
            for j, y in enumerate((0.45, 0.5, 0.55)):   # leather, pleated: each fold a little narrower
                ww = w - (0.02 if j == 1 else 0.0)
                g.box((cx - ww, y, z0), (cx + ww, y + 0.05, z0 + 0.05), LEATHER_B if j != 1 else [(98, 62, 38)])
        g.clear((cx - 0.08, 0.47, -0.28), (cx + 0.08, 0.6, 0.15))                # hollow inside
        g.box((cx - 0.025, 0.45, 0.25), (cx + 0.025, 0.5, 0.45), IRON_D)           # nozzle
    for i in range(-6, 6):   # the clay pipe joining the nozzles, out to the fire
        g.box((i * 0.05, 0.43, 0.42), (i * 0.05 + 0.05, 0.53, 0.5), [(150, 96, 70), (142, 90, 66)])
    for x in (-0.5, 0.45):
        g.box((x, 0.0, -0.45), (x + 0.05, BELLOWS_CAM_Y + 0.1, -0.35), POST)       # cam posts
        g.box((x - 0.02, BELLOWS_CAM_Y - 0.08, -0.48), (x + 0.07, BELLOWS_CAM_Y - 0.03, -0.32), PLANK_D)
    return g


def bellows_cams():
    """The cam shaft about its centre line (along X) with a cam over each
    bellows, half a turn apart, and the drive's stub out of the side."""
    g = Grid(BV)
    g.box((-0.5, -0.04, -0.04), (0.5, 0.04, 0.04), AXLE)
    for n, cx in enumerate(BELLOWS_X):
        s = 1 if n == 0 else -1
        g.box((cx - 0.04, -0.06, -0.06), (cx + 0.04, 0.06, 0.06), PLANK_D)
        g.box((cx - 0.03, s * 0.04, -0.03), (cx + 0.03, s * 0.12, 0.03), PLANK)   # the cam's lobe
    return g


def bellows_top():
    """One bellows' pear-shaped top board about its underside's middle
    (origin), with a tappet arm up its back to the cam."""
    g = Grid(BV)
    for k in range(12):
        z0 = -0.35 + k * 0.05
        w = _taper(z0 + 0.025)
        g.box((-w, 0.0, z0), (w, 0.05, z0 + 0.05), PLANK)
    g.box((-0.06, 0.05, -0.1), (0.06, 0.1, 0.05), PLANK_D)                       # a cleat across it
    g.box((-0.025, 0.05, -0.4), (0.025, BELLOWS_CAM_Y - BELLOWS_TOP_Y - 0.12, -0.35), POST)   # the tappet arm
    g.box((-0.04, BELLOWS_CAM_Y - BELLOWS_TOP_Y - 0.16, -0.42), (0.04, BELLOWS_CAM_Y - BELLOWS_TOP_Y - 0.12, -0.3), PLANK_D)
    return g


def bellows_preview(preview):
    """The bellows drive alone, from the front and the back, both strokes,
    and blowing into a furnace beside it, driven from a mill."""
    from mill_art import water_house
    fr, cams, top = bellows_frame(), bellows_cams(), bellows_top()

    def bel(t=0.0, at=(0, 0, 0), turn=0.0):
        x, y, z = at
        out = [(fr, at), (tilted_x(cams, turn), (x, y + BELLOWS_CAM_Y, z - 0.4))]
        for n, cx in enumerate(BELLOWS_X):
            ph = t if n == 0 else -t
            out.append((top, (x + cx, y + BELLOWS_TOP_Y + ph * BELLOWS_STROKE * 0.5, z)))
        return out

    def furnace():
        g = Grid(BV)
        r = 0.4
        for i in range(-9, 9):
            for k in range(-9, 9):
                px, pz = (i + 0.5) * BV, (k + 0.5) * BV
                d = math.hypot(px, pz)
                if r - 0.1 <= d <= r:
                    g.box((px - 0.025, 0.0, pz - 0.025), (px + 0.025, 0.55, pz + 0.025), [(150, 96, 70), (142, 90, 66)])
                elif d < r - 0.1:
                    g.box((px - 0.025, 0.0, pz - 0.025), (px + 0.025, 0.3, pz + 0.025), [(40, 34, 30), (230, 120, 40), (250, 170, 60)])
        return g

    sheet = Image.new("RGBA", (1600, 1300), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    for n, (yaw, label) in enumerate([(35, "Bellows drive, from the front"), (215, "From the back: the cams over the bellows")]):
        im = voxel_icons.render(centred(merge_cells(bel(0.0))), size=480, ss=2, yaw=math.radians(yaw), pitch=math.radians(24), lay=False, margin=0.05)
        sheet.alpha_composite(im, (20 + n * 500, 40))
        dr.text((30 + n * 500, 18), label, fill=(40, 32, 24, 255))
    im = voxel_icons.render(centred(merge_cells(bel(1.0, turn=math.pi * 0.5))), size=480, ss=2, yaw=math.radians(90), pitch=math.radians(8), lay=False, margin=0.05)
    sheet.alpha_composite(im, (1020, 40))
    dr.text((1030, 18), "Side on: one board lifted, the other pressing down", fill=(40, 32, 24, 255))
    run = [(scaled(water_house(), 1.0, BV), (0, 0, 0)), (scaled(bearings(), 1.0, BV), (1, 0, 0)), (scaled(shaft_rod(), 1.0, BV), (1, SHAFT_Y, 0))]
    run += bel(0.6, (2, 0, 0)) + [(furnace(), (2, 0, 1))]
    im = voxel_icons.render(centred(merge_cells(run)), size=760, ss=2, yaw=math.radians(220), pitch=math.radians(28), lay=False, margin=0.03)
    sheet.alpha_composite(im, (420, 540))
    dr.text((430, 525), "Driven from a mill, blowing into a bowl furnace beside it", fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "bellows_v1.png"))
    print("preview", os.path.join(preview, "bellows_v1.png"))


# --- trip hammer ---------------------------------------------------------------
# Block, question 1473: a trip hammer driven by mill power; it both crushes
# ore and hammers copper (Block, 2026-12-22, on a card). A long helve on an
# axle between two short posts; cams on the drive shaft (along X, at the
# shaft's height) press its tail down, lifting the heavy stone head at its
# other end, and let it go so the head falls on the anvil stone.

TV = 0.05
TRIP_PIVOT = (0.0, 0.85, -0.1)   # the helve's axle
TRIP_CAM_Z = -0.62               # the cam shaft, under the helve's tail
TRIP_LIFT = 0.22                 # radians the helve rocks at the top of a lift (DriveViews.TRIP_ROCK)


def trip_frame():
    """Two short posts carrying the helve's axle, a sill joining them, the
    cam shaft's bearings, and the anvil stone under the head."""
    g = Grid(TV)
    px, py, pz = TRIP_PIVOT
    for x in (-0.2, 0.12):
        g.box((x, 0.0, pz - 0.05), (x + 0.08, py + 0.1, pz + 0.05), POST)      # helve posts
        g.box((x - 0.01, py - 0.05, pz - 0.07), (x + 0.09, py + 0.05, pz + 0.07), PLANK_D)
        g.box((x, 0.0, TRIP_CAM_Z - 0.1), (x + 0.1, SHAFT_Y + 0.05, TRIP_CAM_Z + 0.1), POST)   # cam bearings
    g.box((-0.3, 0.0, TRIP_CAM_Z - 0.1), (0.3, 0.1, pz + 0.1), PLANK_D)       # sills
    g.box((-0.45, 0.0, TRIP_CAM_Z - 0.05), (0.45, 0.1, TRIP_CAM_Z + 0.05), PLANK_D)
    for i in range(-5, 5):   # the anvil: a squat block of stone, roughly dressed
        for k in range(8, 16):
            x0, z0 = i * TV, k * TV
            top = 0.35 if abs(i + 0.5) < 4 and 9 <= k <= 14 else 0.3
            g.box((x0, 0.0, z0), (x0 + TV, top, z0 + TV), STONE if (i + k) % 3 else STONE_D)
    return g


def trip_cams():
    """The cam shaft about its centre line (along X) with two lobes that
    press the helve's tail down twice a turn."""
    g = Grid(TV)
    g.box((-0.5, -0.05, -0.05), (0.5, 0.05, 0.05), AXLE)
    g.box((-0.08, -0.1, -0.1), (0.08, 0.1, 0.1), PLANK_D)                    # the cam's hub
    for sgn in (1, -1):
        g.box((-0.05, -0.04, sgn * 0.08), (0.05, 0.04, sgn * 0.27), PLANK)    # its lobes
    return g


def trip_helve():
    """The helve about its axle (origin), running along Z: the tail over the
    cams at -Z, the stone head at +Z over the anvil, bound on with copper."""
    g = Grid(TV)
    g.box((-0.06, -0.05, TRIP_CAM_Z - 0.08 - TRIP_PIVOT[2]), (0.06, 0.05, 0.85), POST)     # the helve
    g.box((-0.08, -0.07, -0.06), (0.08, 0.07, 0.06), PLANK_D)                  # the axle boss
    g.box((-0.08, -0.08, TRIP_CAM_Z - 0.1 - TRIP_PIVOT[2]), (0.08, -0.04, TRIP_CAM_Z + 0.06 - TRIP_PIVOT[2]), PLANK_D)   # the tail's wear plate
    hz = 0.72
    g.box((-0.08, -0.42, hz - 0.08), (0.08, 0.08, hz + 0.08), STONE)           # the head
    g.box((-0.06, -0.5, hz - 0.06), (0.06, -0.42, hz + 0.06), STONE_D)         # its face
    g.box((-0.09, -0.03, hz - 0.09), (0.09, 0.02, hz + 0.09), COPPER)          # copper band
    return g


def trip_preview(preview):
    """The trip hammer from the front and the back, at rest and lifted, and
    driven from a mill."""
    from mill_art import water_house
    fr, cams, helve = trip_frame(), trip_cams(), trip_helve()

    def trip(lift=0.0, at=(0, 0, 0), turn=0.0):
        x, y, z = at
        px, py, pz = TRIP_PIVOT
        return [(fr, at), (tilted_x(cams, turn), (x, y + SHAFT_Y, z + TRIP_CAM_Z)),
                (tilted_x(helve, -lift * TRIP_LIFT), (x + px, y + py, z + pz))]

    sheet = Image.new("RGBA", (1600, 1300), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    shots = [(trip(0.0), 300, 24, "Trip hammer, the head down on the anvil"), (trip(1.0, turn=1.2), 215, 24, "From the back: a cam pressing the tail"),
             (trip(1.0, turn=1.2), 90, 6, "Side on: lifted, about to fall")]
    for n, (cells, yaw, pitch, label) in enumerate(shots):
        im = voxel_icons.render(centred(merge_cells(cells)), size=480, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
        sheet.alpha_composite(im, (20 + n * 520, 40))
        dr.text((30 + n * 520, 18), label, fill=(40, 32, 24, 255))
    run = [(scaled(water_house(), 1.0, TV), (0, 0, 0)), (scaled(bearings(), 1.0, TV), (1, 0, -0.62)), (scaled(shaft_rod(), 1.0, TV), (1, SHAFT_Y, -0.62))]
    run += trip(0.6, (2, 0, 0), 0.9)
    im = voxel_icons.render(centred(merge_cells(run)), size=760, ss=2, yaw=math.radians(220), pitch=math.radians(28), lay=False, margin=0.03)
    sheet.alpha_composite(im, (420, 540))
    dr.text((430, 525), "Driven from a mill", fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "trip_hammer_v1.png"))
    print("preview", os.path.join(preview, "trip_hammer_v1.png"))


# --- stamp mill ---------------------------------------------------------------

CAM_Y = 1.6


def stamp_frame():
    """Two uprights with guide rails for three stamps, a plank mortar box at
    the foot where the stamps fall, the camshaft's bearings."""
    g = Grid()
    for x in (-0.5, 0.4):
        g.box((x, 0.0, -0.4), (x + 0.1, 2.4, -0.3), POST)
        g.box((x, 0.0, 0.3), (x + 0.1, 2.4, 0.4), POST)
        g.box((x, 0.0, -0.4), (x + 0.1, 0.1, 0.4), POST)
    for y in (1.0, 2.2):   # guide rails front and back
        g.box((-0.5, y, -0.12), (0.5, y + 0.08, -0.06), PLANK_D)
        g.box((-0.5, y, 0.06), (0.5, y + 0.08, 0.12), PLANK_D)
    g.box((-0.5, 0.0, -0.3), (0.5, 0.35, 0.3), PLANK)          # the mortar box
    g.clear((-0.4, 0.15, -0.2), (0.4, 0.36, 0.2))
    g.box((-0.4, 0.1, -0.2), (0.4, 0.15, 0.2), STONE_D)        # its stone bed
    for x in (-0.5, 0.4):
        g.box((x, CAM_Y - 0.1, -0.42), (x + 0.1, CAM_Y + 0.1, -0.22), PLANK_D)   # camshaft bearings (behind the stamps)
    return g


def stamp_cams():
    """The camshaft about its centre line (along X), behind the stamps, with
    a two-lobed cam under each stamp's tappet."""
    g = Grid()
    g.box((-0.5, -0.07, -0.07), (0.5, 0.07, 0.07), AXLE)
    for n, x in enumerate((-0.3, 0.0, 0.3)):
        for s in (1, -1):
            t = n * 1.0
            dy, dz = math.sin(t) * s, math.cos(t) * s
            g.rod((x, 0, 0), (x, dy * 0.2, dz * 0.2), 0.05, PLANK_D)
    return g


def stamp_stem():
    """One stamp: a squared stem with a tappet to catch the cam and a stone
    shoe at its foot, standing on the shoe's sole (origin)."""
    g = Grid()
    g.box((-0.08, 0.0, -0.08), (0.08, 0.2, 0.08), STONE)      # the shoe
    g.box((-0.05, 0.2, -0.05), (0.05, 1.9, 0.05), POST)       # the stem
    g.box((-0.05, 1.35, -0.18), (0.05, 1.42, -0.05), PLANK_D)  # the tappet, out toward the cams
    return g


# --- threshing drum -----------------------------------------------------------


def thresher_case():
    """The boarded case: the drum's hood on legs with a sloping feed board,
    the fan's case below with its spout, straw board at the back."""
    g = Grid()
    for x in (-0.45, 0.35):
        for z in (-0.4, 0.3):
            g.box((x, 0.0, z), (x + 0.1, 0.6, z + 0.1), POST)
    g.box((-0.45, 0.55, -0.4), (0.45, 1.15, 0.4), PLANK)          # drum hood
    g.clear((-0.35, 0.65, -0.3), (0.35, 1.2, 0.3))
    g.box((-0.45, 1.05, -0.4), (0.45, 1.15, -0.3), PLANK_D)
    for s in range(5):   # the feed board sloping in at the front
        g.box((-0.35, 1.1 + s * 0.04, -0.45 - s * 0.08), (0.35, 1.14 + s * 0.04, -0.37 - s * 0.08), PLANK)
    g.box((-0.4, 0.1, -0.35), (0.4, 0.5, 0.3), PLANK_D)          # fan case
    g.box((-0.15, 0.1, 0.3), (0.15, 0.3, 0.5), PLANK)             # grain spout
    g.box((-0.35, 0.9, 0.4), (0.35, 0.95, 0.75), STRAW)           # straw shaken out the back
    return g


def thresher_drum():
    """The drum with its beater bars about its axle (origin), turning about X,
    seen in the open hood, and a drive wheel on the axle's end."""
    g = Grid()
    for n in range(6):
        t = math.radians(n * 60)
        y, z = 0.22 * math.sin(t), 0.22 * math.cos(t)
        g.box((-0.3, y - 0.04, z - 0.04), (0.3, y + 0.04, z + 0.04), PLANK_D)
    g.box((-0.5, -0.05, -0.05), (0.5, 0.05, 0.05), AXLE)
    for j in range(-3, 3):
        for k in range(-3, 3):
            y, z = (j + 0.5) * 0.1, (k + 0.5) * 0.1
            if math.hypot(y, z) <= 0.28:
                g.put_pt((0.47, y, z), PLANK)
    return g


# --- rope walk jack -----------------------------------------------------------

JACK_Y = 0.9


def jack_frame():
    """The jack: a stout post and plank head facing down the walk (+Z), braced
    behind, with the drive's stub shaft out of the side."""
    g = Grid()
    g.box((-0.15, 0.0, -0.2), (0.15, 1.3, 0.0), POST)
    g.box((-0.45, 0.65, 0.0), (0.45, 1.25, 0.1), PLANK)    # the head board the whirls turn in
    g.rod((0.0, 0.0, -0.55), (0.0, 1.0, -0.15), 0.05, POST)  # brace
    g.box((-0.4, 0.0, -0.6), (0.4, 0.1, 0.3), POST)          # sill
    g.rod((0.15, SHAFT_Y, -0.1), (0.5, SHAFT_Y, -0.1), 0.06, AXLE)
    g.rod((-0.15, SHAFT_Y, -0.1), (-0.5, SHAFT_Y, -0.1), 0.06, AXLE)
    return g


def jack_whirls():
    """Three hooked whirls on a plate turning together about the walk's axis
    (Z) through the origin."""
    g = Grid()
    for j in range(-3, 3):
        for i in range(-3, 3):
            x, y = (i + 0.5) * 0.1, (j + 0.5) * 0.1
            if math.hypot(x, y) <= 0.27:
                g.put_pt((x, y, 0.15), PLANK_D)
    for n in range(3):
        t = math.radians(90 + n * 120)
        x, y = 0.16 * math.cos(t), 0.16 * math.sin(t)
        g.rod((x, y, 0.15), (x, y, 0.35), 0.03, IRON_D)
        g.put_pt((x, y + 0.04, 0.35), IRON_D)
    return g


def walk_top():
    """The laying top: a grooved cone of wood the strands close behind, on a
    little sledge, set down the walk."""
    g = Grid()
    g.box((-0.25, 0.0, -0.2), (0.25, 0.1, 0.2), POST)
    for s in range(4):
        r = 0.22 - s * 0.04
        g.box((-r, 0.1 + s * 0.1, -0.1), (r, 0.2 + s * 0.1, 0.1), PLANK)
    return g


# --- export -------------------------------------------------------------------


def strand(a, b):
    """A rope strand from a to b (for the preview; the game stretches the rope part)."""
    g = Grid()
    g.rod(a, b, 0.03, ROPE)
    return g


def scaled(g, f, v=0.03):
    out = Grid(v)
    s = g.v * f
    for k, col in g.c.items():   # each cell as a solid little box, so no holes open up
        out.box((k[0] * s, k[1] * s, k[2] * s), ((k[0] + 1) * s, (k[1] + 1) * s, (k[2] + 1) * s), col)
    return out


def write_lines(path, d):
    with open(path, "w") as f:
        f.write("{\n")
        keys = list(d)
        for n, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(d[k], separators=(",", ":")), "," if n < len(keys) - 1 else ""))
        f.write("}\n")


# --- copper bar and sheet (the trip hammer's drawn stock) -----------------------

# The bar's model is about 28 x 7 x 3.5 cm; lying on the
# ground it is drawn about 1.45 times that (GroundLook), so 40 x 10 x 5 cm: the
# size a bar is drawn at on the anvil.
BAR_V = 0.00861
SHEET_V = 0.008


# The layers of the bar, bottom up: (width in cells, cells cut off each end).
BAR_LAYERS = [(8, 0), (8, 0), (6, 1), (6, 2)]
BAR_LONG = 32
# The inventory icon keeps the stouter shape Block saw it in.
ICON_LAYERS = [(7, 0), (7, 0), (5, 1), (5, 1)]
ICON_LONG = 22
ICON_V = 0.005


def copper_bar(layers=BAR_LAYERS, n=BAR_LONG, v=BAR_V):
    """A bar of metal (0.5 kg) along Z: cast or beaten into a stout ingot bar
    with sloping sides and ends, its top face mottled by the
    hammer (Block, question 1901 (b); made more like an ingot at Block's look,
    2026-12-27: "The bars should look more like ingots"; made bigger,
    2026-12-28: "they look too small placed on the ground")."""
    g = Grid(v)
    wide = layers[0][0]
    for j, (w, cut) in enumerate(layers):   # sloping sides and ends, layer by layer
        x0 = (wide - w) // 2
        for k in range(cut, n - cut):
            for i in range(x0, x0 + w):
                edge = i in (x0, x0 + w - 1) or k in (cut, n - 1 - cut)
                h = abs((i * 73856093) ^ (k * 19349663) ^ (j * 83492791)) % 11
                if j == 3:
                    col = CU_LD if (h % 3 == 0 and not edge) else CU   # the hammered top (CU_LD, which reads as the metal in iron too)
                elif edge and j == 0:
                    col = CU_D
                else:
                    col = CU_D if h == 0 else CU
                g.c[(i, j, k)] = pick(col, (i, j, k))
    return g


def copper_sheet():
    """A copper bar beaten flat into a sheet about 22 cm square (0.5 kg, a
    millimetre or so thick), its edges ragged where the metal spread, the
    face mottled by the hammer (Block, question 1901 (b): bar to sheet)."""
    g = Grid(SHEET_V)
    n = 28
    for i in range(n):
        for k in range(n):
            ei = min(i, n - 1 - i)
            ek = min(k, n - 1 - k)
            h = abs((i * 73856093) ^ (k * 19349663)) % 13
            if ei + ek < 3 or (min(ei, ek) == 0 and h < 4):
                continue   # rounded corners and a ragged spread edge
            if min(ei, ek) == 0:
                col = CU_D
            elif h == 0:
                col = CU_L    # a bright hammer mark
            elif h == 1:
                col = CU_D
            else:
                col = CU
            g.c[(i, 0, k)] = pick(col, (i, 0, k))
    return g


def stock_preview(parts, preview):
    """An ingot, the bar the trip hammer draws from it and the sheet it beats
    the bar into, and a bar on the hammer's anvil."""
    ingot = Grid(0.005)
    for (x0, y0, x1, y1, col) in [(-0.05, 0.0, 0.05, 0.015, CU_D), (-0.04, 0.015, 0.04, 0.028, CU), (-0.025, 0.028, 0.025, 0.035, CU_L)]:
        ingot.box((x0, y0, x0), (x1, y1, x1), col)
    sheet = Image.new("RGBA", (1600, 1000), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    shots = [(ingot, "A copper ingot goes under the hammer..."), (copper_bar(), "...and is drawn out into a bar"), (copper_sheet(), "A bar put back is beaten into sheet")]
    for n, (g, label) in enumerate(shots):
        im = voxel_icons.render(centred(g), size=480, ss=2, yaw=math.radians(35), pitch=math.radians(30), lay=False, margin=0.12)
        sheet.alpha_composite(im, (20 + n * 520, 40))
        dr.text((30 + n * 520, 18), label, fill=(40, 32, 24, 255))
    fr, cams, helve = trip_frame(), trip_cams(), trip_helve()
    px, py, pz = TRIP_PIVOT
    bar = scaled(copper_bar(), 1.0, 0.01)
    on = [(fr, (0, 0, 0)), (tilted_x(cams, 1.2), (0, SHAFT_Y, TRIP_CAM_Z)), (tilted_x(helve, -0.6 * TRIP_LIFT), (px, py, pz)),
          (bar, (-0.01, 0.35, 0.51))]
    im = voxel_icons.render(centred(merge_cells(on)), size=560, ss=2, yaw=math.radians(300), pitch=math.radians(26), lay=False, margin=0.05)
    sheet.alpha_composite(im, (120, 500))
    dr.text((130, 480), "A bar on the trip hammer's anvil", fill=(40, 32, 24, 255))
    for n, k in enumerate(["copper_bar", "copper_sheet"]):
        icon = Image.open("assets/textures/items/%s.png" % k).resize((112, 112), Image.NEAREST)
        sheet.alpha_composite(icon, (900 + n * 250, 640))
        dr.text((900 + n * 250, 760), k + " icon", fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "copper_bar_sheet_v1.png"))
    print("preview", os.path.join(preview, "copper_bar_sheet_v1.png"))


def cast_head(hammered):
    """A cast copper axe head (CopperModels' boxes, in centimetres), lying
    flat, its edge along +Z: rough as cast, or with its edge hammered out
    thin and bright under the trip hammer (Block, question 1901 (c))."""
    g = Grid(0.005)
    g.box((-0.02, 0.0, -0.06), (0.02, 0.012, 0.02), CU_D)          # the butt
    if hammered:
        g.box((-0.035, 0.0, 0.02), (0.035, 0.01, 0.055), CU)       # the blade, drawn thinner toward the edge
        g.box((-0.0375, 0.0, 0.055), (0.0375, 0.005, 0.065), CU)
        g.box((-0.04, 0.0, 0.065), (0.04, 0.005, 0.075), CU_L)     # the edge, flared, thin and bright
    else:
        g.box((-0.035, 0.0, 0.02), (0.035, 0.01, 0.07), CU)        # the blade, thick and blunt as cast
        g.box((-0.035, 0.0, 0.06), (0.035, 0.01, 0.07), CU_D)
    return g


def hammer_steps_preview(preview):
    """A cast axe head on the trip hammer's anvil, and the head before and
    after the hammer has drawn its edge (Block, question 1901 (c): the
    hammer steps of copper recipes done at the trip hammer)."""
    sheet = Image.new("RGBA", (1600, 1000), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    for n, (g, label) in enumerate([(cast_head(False), "A cast axe head, blunt as it comes from the mould"), (cast_head(True), "After the trip hammer: its edge drawn thin and hard")]):
        im = voxel_icons.render(centred(g), size=480, ss=2, yaw=math.radians(35), pitch=math.radians(40), lay=False, margin=0.12)
        sheet.alpha_composite(im, (40 + n * 520, 40))
        dr.text((50 + n * 520, 18), label, fill=(40, 32, 24, 255))
    fr, cams, helve = trip_frame(), trip_cams(), trip_helve()
    px, py, pz = TRIP_PIVOT
    head = scaled(cast_head(False), 1.0, 0.01)
    on = [(fr, (0, 0, 0)), (tilted_x(cams, 1.2), (0, SHAFT_Y, TRIP_CAM_Z)), (tilted_x(helve, -0.6 * TRIP_LIFT), (px, py, pz)), (head, (-0.01, 0.35, 0.6))]
    im = voxel_icons.render(centred(merge_cells(on)), size=560, ss=2, yaw=math.radians(300), pitch=math.radians(26), lay=False, margin=0.05)
    sheet.alpha_composite(im, (1040, 300))
    dr.text((1050, 280), "On the anvil, under the head", fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "trip_hammer_steps_v1.png"))
    print("preview", os.path.join(preview, "trip_hammer_steps_v1.png"))


# --- what copper bar and sheet make (Block, question 1904) ----------------------

def copper_nails():
    """A small heap of square-shanked copper nails with flat heads."""
    g = Grid(0.004)
    lay = [(0.0, 0.0, 0.0, 1), (0.004, 0.0, 0.012, 1), (-0.004, 0.0, -0.012, 1), (0.002, 0.004, 0.006, 1), (0.0, 0.0, 0.03, 0)]
    for (x, y, z, along_x) in lay:
        for t in range(15):    # 6 cm shank, tapering to a point
            w = 0.004 if t < 12 else 0.0
            a = t * 0.004 - 0.03
            p0 = (x + a, y, z) if along_x else (x, y, z + a)
            g.box(p0, (p0[0] + 0.004, y + 0.004, p0[2] + 0.004), CU if t < 13 else CU_D)
        e = -0.034
        h0 = (x + e, y - 0.002, z - 0.004) if along_x else (x - 0.004, y - 0.002, z + e)
        g.box(h0, (h0[0] + (0.004 if along_x else 0.012), y + 0.008, h0[2] + (0.012 if along_x else 0.004)), CU)   # the head, the same metal (filed-bright heads read gold in iron, Block, 2026-12-27)
    return g


def copper_rivets():
    """A pinch of short copper rivets, domed heads up."""
    g = Grid(0.003)
    for (x, z) in [(0, 0), (0.021, 0.006), (-0.018, 0.012), (0.006, -0.021), (-0.015, -0.015), (0.024, -0.018)]:
        g.box((x, 0.0, z), (x + 0.003, 0.009, z + 0.003), CU)            # the shank
        g.box((x - 0.003, 0.009, z - 0.003), (x + 0.006, 0.012, z + 0.006), CU_L)   # the domed head
    return g


def copper_wire():
    """A coil of drawn copper wire, about 10 cm across."""
    g = Grid(0.003)
    for turn in range(3):
        r = 0.045 - turn * 0.003
        for n in range(160):
            a = n / 160 * 2 * math.pi
            col = CU_L if (n + turn * 7) % 23 == 0 else CU
            g.put_pt((r * math.cos(a), 0.0015 + turn * 0.003, r * math.sin(a)), col)
    return g


def copper_pot():
    """A pot of copper sheet riveted along a side seam and round the base,
    with a wire bail to hang it over a fire (about 22 cm across)."""
    v = 0.015
    g = Grid(v)
    R, H = 0.11, 0.165
    nj = int(round(H / v))
    n = int(R / v) + 2
    wall = []
    for i in range(-n, n):
        for k in range(-n, n):
            x, z = (i + 0.5) * v, (k + 0.5) * v
            d = math.hypot(x, z)
            if d > R:
                continue
            g.c[(i, 0, k)] = pick(CU_D, (i, 0, k))     # the base
            if d > R - v:
                wall.append((math.atan2(z, x), i, k))
    wall.sort()
    seam = min(wall, key=lambda w: abs(w[0] - 0.7))
    for m, (ang, i, k) in enumerate(wall):
        for j in range(1, nj):
            rivet = (j == 1 and m % 3 == 0) or ((i, k) == seam[1:] and j % 2 == 0)
            g.c[(i, j, k)] = pick(CU_L if rivet or j == nj - 1 else CU, (i, j, k))
    for n in range(41):     # the bail
        a = n / 40 * math.pi
        g.put_pt((-R * math.cos(a), H + 0.06 * math.sin(a) + 0.005, 0.0), CU_D)
    return g


def copper_hinge_strap():
    """A pair of copper strap hinges: a strap each with a rolled knuckle and
    nail holes, about 30 cm long."""
    g = Grid(0.005)
    for z0 in (0.0, 0.05):
        g.box((0.0, 0.0, z0), (0.3, 0.005, z0 + 0.03), CU)
        g.box((0.0, 0.0, z0 - 0.003), (0.02, 0.02, z0 + 0.033), CU_L)      # the rolled knuckle
        for x in (0.08, 0.16, 0.24):
            g.c.pop((int(x / 0.005), 0, int((z0 + 0.015) / 0.005)), None)   # nail holes
        g.box((0.27, 0.0, z0 + 0.005), (0.3, 0.005, z0 + 0.025), CU_D)    # the tapered end
    return g


def made_from_stock_preview(preview):
    """What copper bar and sheet make (Block, question 1904: drawn pieces
    and riveted vessels)."""
    sheet = Image.new("RGBA", (1600, 1000), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    shots = [(copper_nails(), "Copper nails (from a bar)"), (copper_rivets(), "Copper rivets (from a bar)"), (copper_wire(), "Copper wire (from a bar)"),
             (copper_pot(), "Riveted copper pot (two sheets and rivets)"), (copper_hinge_strap(), "Copper strap hinges (from sheet)")]
    for n, (g, label) in enumerate(shots):
        x, y = 20 + (n % 3) * 520, 40 + (n // 3) * 480
        im = voxel_icons.render(centred(g), size=420, ss=2, yaw=math.radians(35), pitch=math.radians(32), lay=False, margin=0.1)
        sheet.alpha_composite(im, (x, y))
        dr.text((x + 10, y - 22), label, fill=(40, 32, 24, 255))
    for n, k in enumerate(["copper_awl", "copper_fishhook"]):
        icon = Image.open("assets/textures/items/%s.png" % k).resize((128, 128), Image.NEAREST)
        sheet.alpha_composite(icon, (1120 + n * 220, 640))
        dr.text((1120 + n * 220, 780), k + " (as now, also from a bar)", fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "copper_from_stock_v1.png"))
    print("preview", os.path.join(preview, "copper_from_stock_v1.png"))


def drive_metal(grid, metal):
    """Keep timber and swap only cast fittings for the forged alloy."""
    result = Grid(grid.v)
    for cell, colour in grid.c.items():
        if colour in CU + CU_D + CU_L + CU_LD:
            red = colour[0]
            colour = (red, int(red * .79), int(red * .38)) if metal == "bronze" else (red - 66, red - 55, red - 44)
        result.c[cell] = colour
    return result


def tier_sheet(folder):
    """Render the ground kits from their cell records, including the copper reference."""
    with open("assets/models/voxel_items_power.json") as stream:
        kits = json.load(stream)
    sheet = Image.new("RGB", (840, 598), "#eee8d9")
    draw = ImageDraw.Draw(sheet)
    for j, label in enumerate(("Shaft", "Gear box", "Clutch", "Belt pulley")):
        draw.text((190 + j * 179, 28), label, fill="#493626", anchor="mm", font_size=18)
    for i, metal in enumerate(("copper", "bronze", "iron")):
        y = 52 + i * 180
        draw.line((20, y, 820, y), fill="#b8ad99")
        draw.text((18, y + 89), metal.title(), fill="#493626", anchor="lm", font_size=18)
        for j, part in enumerate(("shaft", "gear_box", "clutch", "belt_pulley")):
            icon = voxel_icons.render(kits[metal + "_" + part], size=156, lay=False)
            sheet.paste(icon, (112 + 179 * j, y + 12), icon)
    sheet.save(os.path.join(folder, "2026-12-28-drive-tiers.png"))


def main():
    preview = None
    if "--preview" in sys.argv:
        preview = sys.argv[sys.argv.index("--preview") + 1]
    parts = {
        "bearings": bearings(), "shaft": shaft_rod(), "shaft.copper": copper_shaft_rod(), "gear.cog.copper": copper_gear_cog(),
        "pulley.wheel.copper": pulley_wheel(CU, CU_D, CU), "clutch.rod.copper": clutch_rod(CU, CU_D, CU), "clutch.shaft.copper": clutch_shaft(CU), "clutch.collar.copper": clutch_collar(CU_L, CU_LD), "gear.frame": gear_frame(), "gear.cog": gear_cog(),
        "pulley.wheel": pulley_wheel(), "rope": rope_segment(),
        "clutch.frame": clutch_frame(), "clutch.rod": clutch_rod(), "clutch.shaft": clutch_shaft(), "clutch.collar": clutch_collar(), "clutch.lever": clutch_lever(),
        "saw.frame": saw_frame(), "saw.crank": saw_crank(), "saw.sash": saw_sash(), "saw.log": saw_log(0.0),
        "bellows.frame": bellows_frame(), "bellows.cams": bellows_cams(), "bellows.top": bellows_top(),
        "trip.frame": trip_frame(), "trip.cams": trip_cams(), "trip.helve": trip_helve(),
        "stamp.frame": stamp_frame(), "stamp.cams": stamp_cams(), "stamp.stem": stamp_stem(),
        "thresher.case": thresher_case(), "thresher.drum": thresher_drum(),
        "jack.frame": jack_frame(), "jack.whirls": jack_whirls(), "walk.top": walk_top(),
    }
    models = {"_about": "Placed models of shafts, gear boxes, pulleys, rope belts and the machines they drive (DriveTrain, Machines, DriveViews), cells in voxel_icons' format {v, o, c: [i, j, k, r, g, b]}, each part about its pivot. Made by tools/items/power_art.py; regenerate, don't hand-edit."}
    for k, g in parts.items():
        models[k] = part_entry(g)
    # Where the moving parts' pivots sit on their piece (metres, local axes).
    models["_pivots"] = {"shaft": [0, SHAFT_Y, 0], "shaft.copper": [0, SHAFT_Y, 0], "gear.cog": [0, SHAFT_Y, 0], "gear.cog.copper": [0, SHAFT_Y, 0], "pulley.wheel": [0, SHAFT_Y, 0], "pulley.wheel.copper": [0, SHAFT_Y, 0],
                         "clutch.rod": [0, SHAFT_Y, 0], "clutch.shaft": [0, SHAFT_Y, 0], "clutch.collar": [GAP_X + COLLAR_IN, SHAFT_Y, 0], "clutch.rod.copper": [0, SHAFT_Y, 0], "clutch.shaft.copper": [0, SHAFT_Y, 0], "clutch.collar.copper": [GAP_X + COLLAR_IN, SHAFT_Y, 0], "clutch.lever": list(LEVER_AT),
                         "saw.crank": [0, SHAFT_Y, 0], "saw.sash": [0, SAW_SASH_Y, 0], "saw.log": [0, SAW_CARRIAGE_Y, 0],
                         "bellows.cams": [0, BELLOWS_CAM_Y, -0.4], "bellows.top": [0, BELLOWS_TOP_Y, 0],
                         "trip.cams": [0, SHAFT_Y, TRIP_CAM_Z], "trip.helve": list(TRIP_PIVOT),
                         "stamp.cams": [0, CAM_Y, -0.32], "stamp.stem": [0, 0.15, 0], "thresher.drum": [0, 0.85, 0],
                         "jack.whirls": [0, JACK_Y, 0.0]}
    for key, grid in parts.items():
        if key.endswith(".copper"):
            for metal in ("bronze", "iron"):
                name = key.replace(".copper", "." + metal)
                models[name] = part_entry(drive_metal(grid, metal))
                models["_pivots"][name] = models["_pivots"][key]
    write_lines("assets/models/power_models.json", models)

    def place(*pieces):
        return merge_cells([(parts[k], off) for k, off in pieces])

    whole = {
        "line_shaft": place(("bearings", (0, 0, 0)), ("shaft", (0, SHAFT_Y, 0))),
        "gear_box": place(("gear.frame", (0, 0, 0)), ("gear.cog", (0, SHAFT_Y, 0))),
        "copper_shaft": merge_cells([(scaled(parts["bearings"], 1.0, 0.05), (0, 0, 0)), (parts["shaft.copper"], (0, SHAFT_Y, 0))]),
        "copper_gear_box": merge_cells([(scaled(parts["gear.frame"], 1.0, 0.05), (0, 0, 0)), (parts["gear.cog.copper"], (0, SHAFT_Y, 0))]),
        "belt_pulley": place(("bearings", (0, 0, 0)), ("pulley.wheel", (0, SHAFT_Y, 0))),
        "copper_belt_pulley": place(("bearings", (0, 0, 0)), ("pulley.wheel.copper", (0, SHAFT_Y, 0))),
        "copper_clutch": merge_cells([(parts["clutch.frame"], (0, 0, 0)), (parts["clutch.rod.copper"], (0, SHAFT_Y, 0)), (parts["clutch.shaft.copper"], (0, SHAFT_Y, 0)),
                                      (parts["clutch.collar.copper"], (GAP_X + COLLAR_IN, SHAFT_Y, 0)), (tilted(parts["clutch.lever"], LEVER_TILT), LEVER_AT)]),
        "drive_clutch": merge_cells([(parts["clutch.frame"], (0, 0, 0)), (parts["clutch.rod"], (0, SHAFT_Y, 0)), (parts["clutch.shaft"], (0, SHAFT_Y, 0)),
                                     (parts["clutch.collar"], (GAP_X + COLLAR_IN, SHAFT_Y, 0)), (tilted(parts["clutch.lever"], LEVER_TILT), LEVER_AT)]),
        "stamp_mill": place(("stamp.frame", (0, 0, 0)), ("stamp.cams", (0, CAM_Y, -0.32)),
                            ("stamp.stem", (-0.3, 0.15, 0)), ("stamp.stem", (0.0, 0.35, 0)), ("stamp.stem", (0.3, 0.2, 0))),
        "saw_mill": place(("saw.frame", (0, 0, 0)), ("saw.crank", (0, SHAFT_Y, 0)), ("saw.sash", (0, SAW_SASH_Y, 0))),
        "mill_bellows": place(("bellows.frame", (0, 0, 0)), ("bellows.cams", (0, BELLOWS_CAM_Y, -0.4)),
                              ("bellows.top", (BELLOWS_X[0], BELLOWS_TOP_Y, 0)), ("bellows.top", (BELLOWS_X[1], BELLOWS_TOP_Y, 0))),
        "trip_hammer": place(("trip.frame", (0, 0, 0)), ("trip.cams", (0, SHAFT_Y, TRIP_CAM_Z)), ("trip.helve", TRIP_PIVOT)),
        "threshing_drum": place(("thresher.case", (0, 0, 0)), ("thresher.drum", (0, 0.85, 0))),
        "rope_walk_jack": place(("jack.frame", (0, 0, 0)), ("jack.whirls", (0, JACK_Y, 0.0))),
    }
    # On the ground the small pieces lie as they are, the machines as a
    # scaled-down kit, so a dropped one reads as the thing it makes.
    sizes = {"line_shaft": 0.6, "gear_box": 0.5, "copper_shaft": 0.6, "copper_gear_box": 0.5, "belt_pulley": 0.6, "copper_belt_pulley": 0.6, "drive_clutch": 0.6, "copper_clutch": 0.6, "stamp_mill": 0.3, "saw_mill": 0.28, "mill_bellows": 0.35, "trip_hammer": 0.4, "threshing_drum": 0.4, "rope_walk_jack": 0.45}
    for key, grid in list(whole.items()):
        if key.startswith("copper_"):
            for metal in ("bronze", "iron"):
                name = key.replace("copper_", metal + "_")
                whole[name] = drive_metal(grid, metal)
                sizes[name] = sizes[key]
    kits = {k: centred(scaled(g, sizes[k])) for k, g in whole.items()}
    # The trip hammer's drawn stock lies at its own size, in finer cells.
    kits["copper_bar"] = centred(copper_bar())
    kits["copper_sheet"] = centred(copper_sheet())
    # What bar and sheet make (Block, question 1904).
    for k, f in [("copper_nails", copper_nails), ("copper_rivets", copper_rivets), ("copper_wire", copper_wire), ("copper_pot", copper_pot), ("copper_hinge_straps", copper_hinge_strap)]:
        kits[k] = centred(f())
    ground = {"_about": "Cell models of the mechanical power items lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/power_art.py; regenerate, don't hand-edit."}
    for k, d in kits.items():
        # A metal thing keeps its own colour: toned copper is too grey for
        # StoneLooks to know it, so bronze and iron ones would look like it.
        shade = recolourable if k in METAL_ITEMS else toned
        ground[k] = {"v": d["v"], "o": [round(x, 4) for x in d["o"]], "c": [c[:3] + list(shade(c[3:6])) for c in d["c"]], "src": "tools/items/power_art.py"}
    write_lines("assets/models/voxel_items_power.json", ground)
    for k, d in kits.items():
        icon_of = centred(copper_bar(ICON_LAYERS, ICON_LONG, ICON_V)) if k == "copper_bar" else d
        if k in METAL_ITEMS:
            icon_of = dict(icon_of, c=[c[:3] + list(recolourable(c[3:6])) for c in icon_of["c"]])
        voxel_icons.render(icon_of, lay=False).save("assets/textures/items/%s.png" % k)
        print("icon", k, len(d["c"]), "cells")
    if preview:
        os.makedirs(preview, exist_ok=True)
        # A drive as it stands: a run of shafts, a gear box turning the corner,
        # a pulley belted across, and each machine at its end.
        run = merge_cells(
            [(parts["bearings"], (x, 0, 0)) for x in (-2, -1, 0)] + [(parts["shaft"], (x, SHAFT_Y, 0)) for x in (-2, -1, 0)]
            + [(parts["gear.frame"], (1, 0, 0)), (parts["gear.cog"], (1, SHAFT_Y, 0))]
            + [(parts["bearings"], (1, 0, z)) for z in (1, 2)] + [(parts["shaft"], (1, SHAFT_Y, z)) for z in (1, 2)])
        sheet = Image.new("RGBA", (1600, 1000), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        shots = [(run, "Shafts and a gear box turning the corner"), (whole["stamp_mill"], "Stamp mill"),
                 (whole["threshing_drum"], "Threshing drum and fan"), (whole["rope_walk_jack"], "Rope walk jack")]
        for n, (g, label) in enumerate(shots):
            im = voxel_icons.render(centred(g), size=380, ss=2, yaw=math.radians(35), pitch=math.radians(22), lay=False, margin=0.04)
            sheet.alpha_composite(im, (10 + n * 395, 40))
            dr.text((20 + n * 395, 14), label, fill=(40, 32, 24, 255))
        floor = Grid()
        floor.box((-0.6, 1.4, 2.4), (0.6, 1.5, 3.6), PLANK)
        belt = merge_cells([(floor, (0, 0, 0)), (parts["bearings"], (0, 0, 0)), (parts["pulley.wheel"], (0, SHAFT_Y, 0)),
                            (parts["bearings"], (0, 1.5, 3)), (parts["pulley.wheel"], (0, 1.5 + SHAFT_Y, 3))]
                           + [(strand((0.05, SHAFT_Y + dy, 0.0), (0.05, 1.5 + SHAFT_Y + dy, 3.0)), (0, 0, 0)) for dy in (0.3, -0.3)])
        walk = merge_cells([(parts["jack.frame"], (0, 0, 0)), (parts["jack.whirls"], (0, JACK_Y, 0)), (parts["walk.top"], (0, 0, 4.0))]
                           + [(parts["rope"], (x, JACK_Y, 0.35 + s)) for s in range(4) for x in (-0.04, 0.0, 0.04)])
        for n, (g, label) in enumerate([(belt, "Rope belt up to a floor"), (walk, "Rope walk laying")]):
            im = voxel_icons.render(centred(g), size=380, ss=2, yaw=math.radians(55), pitch=math.radians(18), lay=False, margin=0.04)
            sheet.alpha_composite(im, (10 + n * 395, 470))
            dr.text((20 + n * 395, 446), label, fill=(40, 32, 24, 255))
        for n, k in enumerate(kits):
            icon = Image.open("assets/textures/items/%s.png" % k).resize((112, 112), Image.NEAREST)
            sheet.alpha_composite(icon, (820 + (n % 3) * 250, 500 + (n // 3) * 230))
            dr.text((820 + (n % 3) * 250, 620 + (n // 3) * 230), k + " icon", fill=(40, 32, 24, 255))
        sheet.save(os.path.join(preview, "power_v1.png"))
        print("preview", os.path.join(preview, "power_v1.png"))
        clutch_preview(parts, preview)
        saw_preview(preview)
        copper_preview(parts, preview)
        tier_sheet(preview)
        bellows_preview(preview)
        trip_preview(preview)
        copper_clutch_preview(parts, preview)
        stock_preview(parts, preview)
        hammer_steps_preview(preview)
        made_from_stock_preview(preview)



def tilted(g, ang):
    """g's cells turned by ang about Z through the origin (each cell sampled
    at 8 points so the turned part has no holes)."""
    out = Grid(g.v)
    c, s = math.cos(ang), math.sin(ang)
    for k, col in g.c.items():
        for dx in (0.25, 0.75):
            for dy in (0.25, 0.75):
                for dz in (0.25, 0.75):
                    x, y, z = (k[0] + dx) * g.v, (k[1] + dy) * g.v, (k[2] + dz) * g.v
                    out.put_pt((x * c - y * s, x * s + y * c, z), col)
    return out


def clutch_preview(parts, preview):
    """The clutch thrown in and out, close up from three sides, its faces,
    a throw step by step, and beside a waterwheel mill's house (Block,
    question 1473)."""
    from mill_art import water_house

    def fine(g):
        return g if g.v == FV else scaled(g, 1.0, FV)

    def clutch(t, at=(0, 0, 0), collar=True):
        """The clutch at throw t: 0 thrown in, 1 thrown out."""
        ang = LEVER_TILT * (1.0 - 2.0 * t)
        lv = (at[0] + LEVER_AT[0], at[1] + LEVER_AT[1], at[2] + LEVER_AT[2])
        cx = GAP_X + COLLAR_IN + (COLLAR_OUT - COLLAR_IN) * t
        out = [(parts["clutch.rod"], (at[0], at[1] + SHAFT_Y, at[2])), (parts["clutch.frame"], at),
               (parts["clutch.shaft"], (at[0], at[1] + SHAFT_Y, at[2])), (tilted(parts["clutch.lever"], ang), lv)]
        if collar:
            out.append((parts["clutch.collar"], (at[0] + cx, at[1] + SHAFT_Y, at[2])))
        return [(fine(g), off) for g, off in out]

    sheet = Image.new("RGBA", (1600, 2080), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    views = [(180, 6, "side on, the lever behind"), (215, 28, "from the front"), (-30, 26, "from the lever's side")]
    for n, (t, label) in enumerate([(0.0, "THROWN IN: the pale dogs sit between the red ones, so both shafts turn together"),
                                    (1.0, "THROWN OUT: the lever is pulled, the pale half slides back, a clear gap between the dogs")]):
        g = centred(merge_cells(clutch(t)))
        dr.text((30, 18 + n * 440), label, fill=(40, 32, 24, 255))
        for m, (yaw, pitch, side) in enumerate(views):
            im = voxel_icons.render(g, size=400, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
            sheet.alpha_composite(im, (20 + m * 420, 56 + n * 440))
            dr.text((30 + m * 420, 40 + n * 440), side, fill=(40, 32, 24, 255))
    icon = Image.open("assets/textures/items/drive_clutch.png").resize((128, 128), Image.NEAREST)
    sheet.alpha_composite(icon, (1340, 120))
    dr.text((1340, 260), "drive_clutch icon", fill=(40, 32, 24, 255))
    # The two faces, the halves pulled well apart.
    faces = merge_cells([(parts["clutch.rod"], (0, 0, 0)), (parts["clutch.collar"], (GAP_X + 0.45, 0, 0))])
    im = voxel_icons.render(centred(faces), size=260, ss=2, yaw=math.radians(125), pitch=math.radians(18), lay=False, margin=0.05)
    sheet.alpha_composite(im, (1300, 520))
    dr.text((1300, 500), "the two faces, pulled apart", fill=(40, 32, 24, 255))
    # A throw, step by step (the game slides it over half a second).
    dr.text((30, 898), "A throw, step by step: the lever swings, the pale half slides off the red dogs (in the game this slides over half a second)", fill=(40, 32, 24, 255))
    for m, t in enumerate((0.0, 0.33, 0.67, 1.0)):
        g = centred(merge_cells(clutch(t)))
        im = voxel_icons.render(g, size=380, ss=2, yaw=math.radians(200), pitch=math.radians(14), lay=False, margin=0.05)
        sheet.alpha_composite(im, (20 + m * 395, 920))
        dr.text((30 + m * 395, 1300), ["in: turning together", "lever moving", "dogs clearing", "out: the far shaft stops"][m], fill=(40, 32, 24, 255))
    for n, (t, label) in enumerate([(0.0, "In, beside a mill: the stones lift out, the power goes down the shaft"),
                                    (1.0, "Out: the millstones grind, the shaft stands")]):
        run = [(water_house(), (0, 0, 0))] + clutch(t, (1, 0, 0))
        run += [(parts["bearings"], (2, 0, 0)), (parts["shaft"], (2, SHAFT_Y, 0))]
        run = [(fine(g), off) for g, off in run]
        im = voxel_icons.render(centred(merge_cells(run)), size=740, ss=2, yaw=math.radians(210), pitch=math.radians(22), lay=False, margin=0.03)
        sheet.alpha_composite(im, (20 + n * 790, 1340))
        dr.text((30 + n * 790, 1325), label, fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "clutch_v3.png"))
    print("preview", os.path.join(preview, "clutch_v3.png"))


def saw_preview(preview):
    """The saw mill: standing empty, with timber half sawn, the sash at the
    top and bottom of its stroke, and driven by a shaft from a mill."""
    from mill_art import water_house
    parts = {"frame": saw_frame(), "crank": saw_crank(), "sash": saw_sash()}

    def saw(stroke=0.0, cut=None, at=(0, 0, 0), crank_turn=0.0):
        x, y, z = at
        out = [(parts["frame"], at), (tilted_x(parts["crank"], crank_turn), (x, y + SHAFT_Y, z)),
               (parts["sash"], (x, y + SAW_SASH_Y + stroke, z))]
        if cut is not None:
            out.append((saw_log(cut), (x, y + SAW_CARRIAGE_Y, z)))
            for n in range(2):   # sawn planks stacked beside it
                out.append((plank_board(), (x + 0.75, y + 0.05 * n, z + 0.1 * n)))
        return out

    sheet = Image.new("RGBA", (1600, 1460), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    shots = [(saw(), 35, 22, "Saw mill, empty"), (saw(0.0, 0.0), 35, 22, "Raw timber half sawn on the carriage"),
             (saw(0.0, 0.0), 125, 14, "From the other side")]
    for n, (run, yaw, pitch, label) in enumerate(shots):
        im = voxel_icons.render(centred(merge_cells(run)), size=500, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
        sheet.alpha_composite(im, (20 + n * 520, 40))
        dr.text((30 + n * 520, 18), label, fill=(40, 32, 24, 255))
    for n, (st, turn, label) in enumerate([(SAW_STROKE * 0.5, 0.0, "Top of the stroke (crank pin up)"), (-SAW_STROKE * 0.5, math.pi, "Bottom of the stroke (crank pin down)")]):
        im = voxel_icons.render(centred(merge_cells(saw(st, crank_turn=turn))), size=380, ss=2, yaw=math.radians(160), pitch=math.radians(10), lay=False, margin=0.05)
        sheet.alpha_composite(im, (20 + n * 390, 580))
        dr.text((30 + n * 390, 560), label, fill=(40, 32, 24, 255))
    run = [(scaled(water_house(), 1.0, SV), (0, 0, 0))] + [(scaled(bearings(), 1.0, SV), (1, 0, 0)), (scaled(shaft_rod(), 1.0, SV), (1, SHAFT_Y, 0))] + saw(0.0, 0.0, (2, 0, 0))
    im = voxel_icons.render(centred(merge_cells(run)), size=780, ss=2, yaw=math.radians(215), pitch=math.radians(24), lay=False, margin=0.03)
    sheet.alpha_composite(im, (800, 560))
    dr.text((810, 545), "Driven from a waterwheel mill along a shaft", fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "saw_v1.png"))
    print("preview", os.path.join(preview, "saw_v1.png"))


def copper_clutch_preview(parts, preview):
    """The copper clutch, thrown in and out, and the copper pulley beside the
    wooden ones (Block, question 1737 (d): copper clutches and pulleys too,
    so a whole run carries 15 kW)."""
    def clutch(sfx, out=0.0, at=(0, 0, 0)):
        x, y, z = at
        lx, ly, lz = LEVER_AT
        return [(parts["clutch.frame"], at), (parts["clutch.rod" + sfx], (x, y + SHAFT_Y, z)), (parts["clutch.shaft" + sfx], (x, y + SHAFT_Y, z)),
                (parts["clutch.collar" + sfx], (x + GAP_X + COLLAR_IN + COLLAR_OUT * out, y + SHAFT_Y, z)),
                (tilted(parts["clutch.lever"], LEVER_TILT - 2 * LEVER_TILT * out), (x + lx, y + ly, z + lz))]

    def pulley(sfx, at=(0, 0, 0)):
        x, y, z = at
        return [(parts["bearings"], at), (parts["pulley.wheel" + sfx], (x, y + SHAFT_Y, z))]

    sheet = Image.new("RGBA", (1600, 1000), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    shots = [(clutch(".copper", 0.0), "Copper clutch, thrown in"), (clutch(".copper", 1.0), "Thrown out: the bright half slid back"),
             (clutch("", 0.0), "The wooden clutch, for comparison")]
    for n, (cells, label) in enumerate(shots):
        im = voxel_icons.render(centred(merge_cells(cells)), size=480, ss=2, yaw=math.radians(30), pitch=math.radians(24), lay=False, margin=0.05)
        sheet.alpha_composite(im, (20 + n * 520, 40))
        dr.text((30 + n * 520, 18), label, fill=(40, 32, 24, 255))
    for n, (cells, label) in enumerate([(pulley(".copper"), "Copper belt pulley"), (pulley(""), "Wooden belt pulley")]):
        im = voxel_icons.render(centred(merge_cells(cells)), size=420, ss=2, yaw=math.radians(55), pitch=math.radians(20), lay=False, margin=0.05)
        sheet.alpha_composite(im, (60 + n * 460, 540))
        dr.text((70 + n * 460, 518), label, fill=(40, 32, 24, 255))
    for n, k in enumerate(["copper_clutch", "copper_belt_pulley"]):
        icon = Image.open("assets/textures/items/%s.png" % k).resize((112, 112), Image.NEAREST)
        sheet.alpha_composite(icon, (1060 + n * 250, 640))
        dr.text((1060 + n * 250, 760), k + " icon", fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "copper_clutch_pulley_v1.png"))
    print("preview", os.path.join(preview, "copper_clutch_pulley_v1.png"))


def copper_preview(parts, preview):
    """Copper shafts and a copper gear box beside the wooden ones (Block,
    question 1733: metal shafts and gears sooner, in cast copper)."""
    def f(g):
        return g if g.v == 0.05 else scaled(g, 1.0, 0.05)
    sheet = Image.new("RGBA", (1600, 900), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    wood = [(f(parts["bearings"]), (x, 0, 0)) for x in (0, 1)] + [(f(parts["shaft"]), (x, SHAFT_Y, 0)) for x in (0, 1)] + [(f(parts["gear.frame"]), (2, 0, 0)), (f(parts["gear.cog"]), (2, SHAFT_Y, 0))]
    cu = [(f(parts["bearings"]), (x, 0, 0)) for x in (0, 1)] + [(parts["shaft.copper"], (x, SHAFT_Y, 0)) for x in (0, 1)] + [(f(parts["gear.frame"]), (2, 0, 0)), (parts["gear.cog.copper"], (2, SHAFT_Y, 0))]
    for n, (run, label) in enumerate([(wood, "Wooden: two drive shafts and a gear box (about 4 horsepower)"), (cu, "Cast copper: the same run (carries far more)")]):
        im = voxel_icons.render(centred(merge_cells(run)), size=760, ss=2, yaw=math.radians(30), pitch=math.radians(42), lay=False, margin=0.04)
        sheet.alpha_composite(im, (20 + n * 790, 40))
        dr.text((30 + n * 790, 18), label, fill=(40, 32, 24, 255))
    for n, k in enumerate(["copper_shaft", "copper_gear_box"]):
        icon = Image.open("assets/textures/items/%s.png" % k).resize((112, 112), Image.NEAREST)
        sheet.alpha_composite(icon, (620 + n * 250, 760))
        dr.text((620 + n * 250, 740), k + " icon", fill=(40, 32, 24, 255))
    sheet.save(os.path.join(preview, "copper_drive_v1.png"))
    print("preview", os.path.join(preview, "copper_drive_v1.png"))


def tilted_x(g, ang):
    """g's cells turned by ang about X through the origin."""
    out = Grid(g.v)
    c, s = math.cos(ang), math.sin(ang)
    for k, col in g.c.items():
        for dx in (0.25, 0.75):
            for dy in (0.25, 0.75):
                for dz in (0.25, 0.75):
                    x, y, z = (k[0] + dx) * g.v, (k[1] + dy) * g.v, (k[2] + dz) * g.v
                    out.put_pt((x, y * c - z * s, y * s + z * c), col)
    return out


def plank_board():
    """A sawn plank lying flat (for the preview's stack)."""
    g = Grid(SV)
    g.box((-0.12, 0.0, -0.6), (0.12, 0.05, 0.6), SAPWOOD)
    return g


if __name__ == "__main__":
    main()
