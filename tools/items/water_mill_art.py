"""Voxel art for automation step 3's big water mill (asked for by Block, 2026-12-28: "a dam
feeds a large wheel that runs your saw, winch and grindstone"; docs/roadmap/automation.md):
- the overshot wheel, with bronze: a 4 m wheel of buckets between two rims, set in a pit below
  a dam, a plank flume on trestles carrying the dam's spill onto its top (question 1474 (b));
  its axle runs into a wheelhouse, where a pit wheel turns a lantern on the drive's shaft,
  which leaves the house at the drive's height so shafts, belts and machines take it on;
- the powered winch: a rope drum in a frame over a hoist's opening, belted from a drive shaft,
  with a lever at the top and a pull cord hanging down so the hoist is called from either end
  (question 101914).

Drawn in the blocky style of tools/items/power_art.py, drive_parts_art.py and
grindstone_art.py, whose helpers this reuses.
Run from the repository root: python3 -I -B tools/items/water_mill_art.py --preview DIR writes
DIR/water_mill_v1.png.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402
from mill_art import Grid, PLANK, PLANK_D, POST, AXLE, ROOF, STONE, STONE_D, DOOR, merge_cells, centred  # noqa: E402
from power_art import SHAFT_Y, scaled, shaft_rod, bearings, pulley_wheel, saw_frame, saw_crank, saw_sash, saw_log, SAW_SASH_Y, SAW_CARRIAGE_Y  # noqa: E402
from drive_parts_art import _disc_x, _disc_x_at, LEATHER, LEATHER_D  # noqa: E402
from grindstone_art import powered_grindstone  # noqa: E402

V = 0.05
BRONZE = [(184, 146, 76), (176, 138, 70), (192, 154, 82)]
BRONZE_D = [(140, 108, 54)]
WATER = [(78, 104, 112), (72, 98, 106), (84, 110, 118)]
FOAM = [(196, 210, 214), (184, 200, 206)]
ROPE = [(196, 168, 112), (176, 148, 96)]
EARTH = [(118, 96, 70), (110, 90, 66)]

W_R = 2.0        # the wheel's radius: a 4 m overshot wheel
W_W = 0.8        # its width between the rims
HUB_Y = 2.3      # the hub above the pit floor
FLUME_Y = HUB_Y + W_R + 0.25   # the flume's floor, just over the wheel's top
DAM_Z = -2.6     # the dam's downstream face; the wheel's hub at z 0


def overshot_wheel():
    """The wheel about its hub, turning about X: two plank rims, eight spokes each side,
    32 buckets between the rims (a sole plate and a lip), a bronze-banded axle."""
    g = Grid(V)
    for x in (-W_W * 0.5 - 0.06, W_W * 0.5):
        _disc_x(g, x, x + 0.06, W_R, PLANK_D, r0=W_R - 0.3)
        for n in range(8):
            a = n * math.tau / 8 + 0.2
            g.rod((x + 0.03, 0.0, 0.0), (x + 0.03, (W_R - 0.25) * math.cos(a), (W_R - 0.25) * math.sin(a)), 0.05, POST)
    _disc_x(g, -W_W * 0.5, W_W * 0.5, W_R - 0.28, PLANK, r0=W_R - 0.34)   # the sole
    for n in range(32):
        a = n * math.tau / 32
        for s in range(6):   # each bucket's floor, bent forward toward its lip
            rr = W_R - 0.31 + s * 0.05
            aa = a + s * 0.03
            y, z = rr * math.cos(aa), rr * math.sin(aa)
            g.box((-W_W * 0.5, y - 0.025, z - 0.025), (W_W * 0.5, y + 0.025, z + 0.025), PLANK)
    g.box((-W_W * 0.5 - 0.5, -0.12, -0.12), (W_W * 0.5 + 1.7, 0.12, 0.12), AXLE)
    for x in (-W_W * 0.5 - 0.2, W_W * 0.5 + 0.2, W_W * 0.5 + 1.5):   # bronze bands and gudgeons
        g.box((x - 0.05, -0.15, -0.15), (x + 0.05, 0.15, 0.15), BRONZE)
    for x in (-W_W * 0.5, W_W * 0.5 - 0.02):   # water in the buckets on the falling side
        for n in range(9, 16):
            a = n * math.tau / 32
            y, z = (W_R - 0.2) * math.cos(a), (W_R - 0.2) * math.sin(a)
            if z > 0:
                g.box((-W_W * 0.5 + 0.06, y - 0.06, z - 0.06), (W_W * 0.5 - 0.06, y + 0.04, z + 0.06), WATER)
    return g


def wheel_pit():
    """The stone-lined pit the wheel turns in, with the tail water running out of it."""
    g = Grid(V)
    x0, x1 = -W_W * 0.5 - 0.45, W_W * 0.5 + 0.35
    g.box((x0, -0.2, -2.4), (x1, 0.0, 2.6), STONE_D)
    for x in (x0, x1 - 0.2):
        g.box((x, 0.0, -2.4), (x + 0.2, 0.9, 2.6), STONE)
    g.box((x0 + 0.2, 0.0, -2.4), (x1 - 0.2, 0.15, 2.6), WATER)
    for z in (1.6, 2.0):
        g.box((x0 + 0.25, 0.15, z), (x1 - 0.25, 0.2, z + 0.15), FOAM)
    for x in (x0, x1 - 0.2):   # the axle's bearing blocks on the pit walls
        g.box((x - 0.05, 0.9, -0.2), (x + 0.25, HUB_Y - 0.12, 0.2), STONE)
        g.box((x - 0.05, HUB_Y - 0.14, -0.2), (x + 0.25, HUB_Y - 0.1, 0.2), BRONZE_D)
    return g


def dam_and_pool():
    """A length of the dam (fitted stone faced with logs) holding the pool, its spill
    gate open into the flume."""
    g = Grid(V)
    top = FLUME_Y + 0.35
    g.box((-2.4, -0.2, DAM_Z - 1.0), (2.6, top, DAM_Z), STONE)
    for y in range(int(top / 0.3)):
        g.box((-2.4, y * 0.3, DAM_Z - 0.02), (2.6, y * 0.3 + 0.26, DAM_Z + 0.04), POST if y % 2 else PLANK_D)
    g.box((-2.4, top - 0.15, DAM_Z - 3.2), (2.6, top - 0.05, DAM_Z - 1.0), WATER)   # the pool behind
    g.clear((-W_W * 0.5 + 0.05, FLUME_Y + 0.05, DAM_Z - 1.1), (W_W * 0.5 - 0.05, top + 0.2, DAM_Z + 0.1))   # the spill gate
    g.box((-W_W * 0.5 + 0.05, FLUME_Y + 0.05, DAM_Z - 1.0), (W_W * 0.5 - 0.05, FLUME_Y + 0.2, DAM_Z + 0.05), WATER)
    for x in (-W_W * 0.5 - 0.05, W_W * 0.5 - 0.05):   # the gate's posts and its raised board
        g.box((x, FLUME_Y, DAM_Z - 0.15), (x + 0.1, top + 0.5, DAM_Z + 0.05), POST)
    g.box((-W_W * 0.5 - 0.05, top + 0.3, DAM_Z - 0.12), (W_W * 0.5 + 0.05, top + 0.45, DAM_Z + 0.02), PLANK)
    return g


def flume():
    """The plank flume from the spill gate over the wheel's top, on two trestles, with the
    water in it pouring off its end into the buckets just past the top."""
    g = Grid(V)
    z0, z1 = DAM_Z, 0.35
    g.box((-W_W * 0.5 - 0.06, FLUME_Y - 0.06, z0), (W_W * 0.5 + 0.06, FLUME_Y, z1), PLANK_D)
    for x in (-W_W * 0.5 - 0.06, W_W * 0.5):
        g.box((x, FLUME_Y, z0), (x + 0.06, FLUME_Y + 0.3, z1), PLANK)
    g.box((-W_W * 0.5, FLUME_Y, z0), (W_W * 0.5, FLUME_Y + 0.15, z1), WATER)
    for z in (-1.9, -1.0):   # trestles down to the pit walls
        for x in (-W_W * 0.5 - 0.45, W_W * 0.5 + 0.25):
            g.box((x, 0.9, z), (x + 0.1, FLUME_Y - 0.06, z + 0.1), POST)
        g.box((-W_W * 0.5 - 0.45, FLUME_Y - 0.16, z), (W_W * 0.5 + 0.35, FLUME_Y - 0.06, z + 0.1), POST)
    for s in range(5):   # the water falling off the end into the buckets
        g.box((-W_W * 0.5 + 0.08, FLUME_Y - 0.1 - s * 0.08, z1 + s * 0.03), (W_W * 0.5 - 0.08, FLUME_Y - 0.02 - s * 0.08, z1 + 0.08 + s * 0.03), FOAM if s % 2 else WATER)
    return g


HOUSE_X0 = W_W * 0.5 + 0.55
HOUSE_X1 = HOUSE_X0 + 2.0


def wheelhouse():
    """The plank house beside the pit: the axle comes in through its wall to a pit wheel
    (drawn with the gearing), a door at the back, a shingled roof, and a hole low in the far
    wall where the drive shaft leaves at the drive's height."""
    g = Grid(V)
    x0, x1, z0, z1 = HOUSE_X0, HOUSE_X1, -1.3, 1.3
    g.box((x0, 0.0, z0), (x1, 3.3, z1), PLANK)
    g.clear((x0 + 0.1, 0.0, z0 + 0.1), (x1 - 0.1, 3.2, z1 - 0.1))
    for x in (x0, x1 - 0.12):
        for z in (z0, z1 - 0.12):
            g.box((x, 0.0, z), (x + 0.12, 3.4, z + 0.12), POST)
    g.clear((x0 - 0.1, HUB_Y - 0.2, -0.2), (x0 + 0.2, HUB_Y + 0.2, 0.2))   # where the axle comes in
    g.clear((x1 - 0.2, SHAFT_Y - 0.15, -0.15), (x1 + 0.1, SHAFT_Y + 0.15, 0.15))   # where the shaft leaves
    g.box((x0 + 0.6, 0.0, z1 - 0.05), (x0 + 1.3, 1.9, z1 + 0.02), DOOR)
    for step in range(9):   # gable roof, ridge along x
        y = 3.3 + step * 0.15
        w = 1.5 - step * 0.18
        if w <= 0:
            break
        g.box((x0 - 0.15, y, -w), (x1 + 0.15, y + 0.15, w), ROOF)
    # cut the near (+z) wall open a little in the preview so the gearing shows
    return g


def gearing():
    """Inside the house: the pit wheel on the big axle (a pegged rim on four arms) turning a
    lantern pinion on a low lay shaft that runs out through the far wall."""
    g = Grid(V)
    px = HOUSE_X0 + 0.6
    pr = HUB_Y - SHAFT_Y - 0.25
    _disc_x_at(g, px, px + 0.1, pr, PLANK, HUB_Y)
    _disc_x_at(g, px, px + 0.1, pr - 0.15, PLANK_D, HUB_Y)
    inner = Grid(V)
    _disc_x_at(inner, px - 0.05, px + 0.15, pr - 0.16, PLANK, HUB_Y)
    for k in inner.c:
        g.c.pop(k, None)
    for n in range(4):
        a = n * math.tau / 4 + 0.3
        g.rod((px + 0.05, HUB_Y, 0.0), (px + 0.05, HUB_Y + (pr - 0.1) * math.cos(a), (pr - 0.1) * math.sin(a)), 0.05, PLANK_D)
    for n in range(28):   # cogs round the rim, facing the lantern
        a = n * math.tau / 28
        y, z = HUB_Y + pr * math.cos(a), pr * math.sin(a)
        g.box((px + 0.1, y - 0.03, z - 0.03), (px + 0.2, y + 0.03, z + 0.03), POST)
    ly = HUB_Y - pr - 0.12
    for n in range(8):   # the lantern: staves between two discs, under the pit wheel's rim
        a = n * math.tau / 8
        g.box((px + 0.1, ly + 0.12 * math.cos(a) - 0.02, 0.12 * math.sin(a) - 0.02), (px + 0.32, ly + 0.12 * math.cos(a) + 0.02, 0.12 * math.sin(a) + 0.02), POST)
    # the lantern's upright shaft down to a crown on the lay shaft would be the real way; drawn
    # simply here as a short drop and the lay shaft running out of the house
    g.box((px + 0.18, SHAFT_Y, -0.06), (px + 0.26, ly, 0.06), AXLE)
    g.box((px + 0.1, SHAFT_Y - 0.08, -0.08), (HOUSE_X1 + 0.4, SHAFT_Y + 0.08, 0.08), AXLE)
    _disc_x(g, px + 0.12, px + 0.32, 0.18, PLANK_D)
    g.box((HOUSE_X1 + 0.2, SHAFT_Y - 0.11, -0.11), (HOUSE_X1 + 0.3, SHAFT_Y + 0.11, 0.11), BRONZE)
    return g


def _lift(g, dy):
    out = Grid(g.v)
    for k, c in g.c.items():
        out.put_pt(((k[0] + 0.5) * g.v, (k[1] + 0.5) * g.v + dy, (k[2] + 0.5) * g.v), c)
    return out


def water_mill(open_house=False):
    parts = [(_lift(overshot_wheel(), HUB_Y), (0, 0, 0)), (wheel_pit(), (0, 0, 0)), (dam_and_pool(), (0, 0, 0)), (flume(), (0, 0, 0)),
             (gearing(), (0, 0, 0))]
    h = wheelhouse()
    if open_house:
        h.clear((HOUSE_X0 + 0.12, 0.0, 1.1), (HOUSE_X1 - 0.12, 3.25, 1.4))
        h.clear((HOUSE_X0 - 0.2, 3.25, -1.6), (HOUSE_X1 + 0.2, 5.0, 1.6))
    parts.append((h, (0, 0, 0)))
    return parts


# --- the powered winch ------------------------------------------------------------

DRUM_R = 0.28
DRUM_Y = 1.4


def winch_frame():
    """Two A-frames either side of the hoist's opening carrying the drum's axle, a belt
    pulley's stand below, the lever at the top and the pull cord's bell crank."""
    g = Grid(V)
    for x in (-0.6, 0.5):
        g.rod((x + 0.05, 0.0, -0.5), (x + 0.05, DRUM_Y, 0.0), 0.05, POST)
        g.rod((x + 0.05, 0.0, 0.5), (x + 0.05, DRUM_Y, 0.0), 0.05, POST)
        g.box((x, 0.5, -0.32), (x + 0.1, 0.58, 0.32), POST)
        g.box((x - 0.02, DRUM_Y - 0.1, -0.1), (x + 0.12, DRUM_Y + 0.08, 0.1), BRONZE_D)
    g.box((-0.6, 0.0, -0.6), (0.6, 0.06, -0.5), PLANK_D)
    g.box((-0.6, 0.0, 0.5), (0.6, 0.06, 0.6), PLANK_D)
    # the lever (clutch: wind, hold, let down) on the near frame
    g.rod((0.62, DRUM_Y - 0.1, 0.3), (0.62, DRUM_Y + 0.6, 0.45), 0.03, PLANK_D)
    g.box((0.58, DRUM_Y + 0.56, 0.41), (0.68, DRUM_Y + 0.68, 0.51), BRONZE)
    # the pull cord from the lever down the shaft
    g.rod((0.62, DRUM_Y + 0.55, 0.45), (0.62, -1.6, 0.45), 0.012, ROPE)
    g.box((0.58, -1.7, 0.41), (0.66, -1.6, 0.49), PLANK_D)
    return g


def winch_drum():
    g = Grid(V)
    _disc_x(g, -0.5, 0.42, DRUM_R, PLANK)
    for x in (-0.55, 0.42):
        _disc_x(g, x, x + 0.06, DRUM_R + 0.1, PLANK_D)
    for n in range(14):   # rope wound on it
        x = -0.48 + n * 0.065
        _disc_x(g, x, x + 0.05, DRUM_R + 0.04, ROPE, r0=DRUM_R)
    g.box((-0.7, -0.05, -0.05), (0.75, 0.05, 0.05), AXLE)
    _disc_x(g, 0.6, 0.7, 0.32, PLANK_D, PLANK, r0=0.06)   # the belt pulley on its end
    return g


def winch(with_load=True):
    parts = [(winch_frame(), (0, 0, 0)), (_lift(winch_drum(), DRUM_Y), (0, 0, 0))]
    rope = Grid(V)
    rope.rod((-0.1, DRUM_Y - DRUM_R, 0.0), (-0.1, -1.6, 0.0), 0.02, ROPE)
    parts.append((rope, (0, 0, 0)))
    if with_load:
        load = Grid(V)
        load.box((-0.35, -2.1, -0.3), (0.15, -1.6, 0.3), PLANK_D)
        load.box((-0.32, -1.65, -0.27), (0.12, -1.6, 0.27), STONE)
        parts.append((load, (0, 0, 0)))
    # the opening it hangs over, its curb of planks
    curb = Grid(V)
    curb.box((-0.6, -0.05, -0.5), (0.5, 0.0, 0.5), PLANK_D)
    curb.clear((-0.45, -0.1, -0.35), (0.25, 0.05, 0.35))
    parts.append((curb, (0, 0, 0)))
    # a belt down to a drive shaft beside it
    belt = Grid(V)
    for s in range(40):
        t = s / 39.0
        y = DRUM_Y + (SHAFT_Y - DRUM_Y) * t
        belt.box((0.62, y - 0.025, -0.33 + 0.0 * t), (0.68, y + 0.025, -0.28), LEATHER)
        belt.box((0.62, y - 0.025, 0.28), (0.68, y + 0.025, 0.33 - 0.0 * t), LEATHER)
    parts.append((belt, (0, 0, 0)))
    return parts


def floor(x0, x1, z0, z1, y=0.0, col=EARTH):
    g = Grid(V)
    g.box((x0, y - 0.1, z0), (x1, y, z1), col)
    return g


def saw_mill(at):
    x, y, z = at
    return [(saw_frame(), at), (saw_crank(), (x, y + SHAFT_Y, z)), (saw_sash(), (x, y + SAW_SASH_Y, z)), (saw_log(0.0), (x, y + SAW_CARRIAGE_Y, z))]


def shaft_run(x0, n, z=0.0):
    out = []
    for i in range(n):
        out.append((scaled(shaft_rod(), 1.0, V), (x0 + i + 0.5, SHAFT_Y, z)))
        out.append((scaled(bearings(), 1.0, V), (x0 + i + 0.5, 0.0, z)))
    return out


def whole_mill():
    """The whole big mill: dam, flume, wheel and house, the drive shaft running out to a
    grindstone, the saw and the winch over a shaft opening."""
    parts = water_mill(open_house=True)
    x = HOUSE_X1 + 0.4
    parts += shaft_run(x, 3)
    parts.append((powered_grindstone_scaled(), (x + 3.2, 0, 1.0)))
    parts += shaft_run(x + 3.0, 2)
    parts += saw_mill((x + 5.6, 0, -0.1))
    parts += shaft_run(x + 5.0, 3)
    parts += [(g, (o[0] + x + 8.5, o[1], o[2] + 1.0)) for g, o in winch(with_load=False)]
    parts.append((floor(-2.4, x + 10, -1.6, 3.0), (0, 0, 0)))
    return parts


def powered_grindstone_scaled():
    return merge_cells([(scaled(merge_cells(powered_grindstone()), 1.0, V), (0, 0, 0))])


def preview(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (1900, 1640), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)

    def put(parts, at, size, label, yaw=35, pitch=24):
        im = voxel_icons.render(centred(merge_cells(parts)), size=size, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.04)
        sheet.alpha_composite(im, at)
        dr.text((at[0] + 10, at[1] - 16), label, fill=(40, 32, 24, 255))

    put(water_mill(), (20, 40), 600, "Overshot wheel (bronze): a 4 m wheel below a dam, fed by a flume from its spill gate", yaw=30, pitch=20)
    put(water_mill(open_house=True), (640, 40), 600, "Wheelhouse, roof and front off: pit wheel, lantern, drive shaft leaving low", yaw=-25, pitch=38)
    put(winch(), (1280, 60), 560, "Powered winch over a hoist opening: belt, drum, lever and pull cord", yaw=40, pitch=18)
    put(whole_mill(), (20, 700), 920, "The big mill: wheel, then a shaft to the grindstone, the saw and the winch", yaw=-30, pitch=26)
    put(whole_mill(), (960, 700), 920, "The same from downstream", yaw=20, pitch=22)
    path = os.path.join(out_dir, "water_mill_v1.png")
    sheet.save(path)
    print("preview", path)


# --- the placed parts and the icons --------------------------------------------

def flume_segment():
    """One block of flume along z (its floor at y 0), for the run from the wheel to the dam."""
    g = Grid(V)
    g.box((-W_W * 0.5 - 0.06, -0.06, -0.5), (W_W * 0.5 + 0.06, 0.0, 0.5), PLANK_D)
    for x in (-W_W * 0.5 - 0.06, W_W * 0.5):
        g.box((x, 0.0, -0.5), (x + 0.06, 0.3, 0.5), PLANK)
    g.box((-W_W * 0.5, 0.0, -0.5), (W_W * 0.5, 0.15, 0.5), WATER)
    g.box((-W_W * 0.5 - 0.06, -0.16, -0.05), (W_W * 0.5 + 0.06, -0.06, 0.05), POST)   # a cross beam under it
    return g


def flume_leg():
    """A trestle's two posts, a metre tall, stretched down to the ground under the flume."""
    g = Grid(V)
    for x in (-W_W * 0.5 - 0.1, W_W * 0.5):
        g.box((x, 0.0, -0.05), (x + 0.1, 1.0, 0.05), POST)
    return g


def spill_gate():
    """The gate at the dam's spill (its floor at y 0 at the dam's face, z 0): two posts and the
    raised board, the water pouring through into the flume."""
    g = Grid(V)
    for x in (-W_W * 0.5 - 0.1, W_W * 0.5):
        g.box((x, -0.06, -0.15), (x + 0.1, 0.9, 0.05), POST)
    g.box((-W_W * 0.5 - 0.1, 0.7, -0.12), (W_W * 0.5 + 0.1, 0.85, 0.02), PLANK)
    g.box((-W_W * 0.5, 0.0, -0.15), (W_W * 0.5, 0.18, 0.05), FOAM)
    return g


def house_part():
    """Everything that stands still about the wheel: its pit, the flume's last length over
    the wheel with its pour, the wheelhouse with its gearing, and the shaft's stub out of the
    far wall to the block's edge, where the first drive piece takes it on."""
    g = merge_cells([(wheel_pit(), (0, 0, 0)), (wheelhouse(), (0, 0, 0)), (gearing(), (0, 0, 0))])
    fl = flume()
    fl.clear((-2.0, -1.0, DAM_Z - 1.0), (2.0, FLUME_Y + 1.0, -W_R - 0.5))   # the run to the dam is drawn block by block
    for k, c in fl.c.items():
        g.c[k] = c
    g.box((HOUSE_X1 + 0.3, SHAFT_Y - 0.08, -0.08), (3.5, SHAFT_Y + 0.08, 0.08), AXLE)
    return g


def winch_frame_part():
    """The winch's frame for the game: its pull cord cut off at the floor (the hoist's own rope
    hangs down the hole beside it)."""
    g = winch_frame()
    g.clear((0.5, -2.0, 0.3), (0.75, 0.04, 0.6))
    return g


def coarse(g, v=0.1):
    """g's cells put into a grid of v metres (the big placed parts are drawn at the mills' own
    0.1 m cells, so their meshes stay small)."""
    out = Grid(v)
    for k, c in g.c.items():
        p = ((k[0] + 0.5) * g.v, (k[1] + 0.5) * g.v, (k[2] + 0.5) * g.v)
        key = tuple(int(math.floor(x / v)) for x in p)
        if key not in out.c:
            out.c[key] = c
    return out


def write_lines(path, d):
    import json
    keys = list(d.keys())
    with open(path, "w") as f:
        f.write("{\n")
        for n, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(d[k], separators=(",", ":")), "," if n < len(keys) - 1 else ""))
        f.write("}\n")


def main():
    """The overshot wheel's placed parts (assets/models/mill_models_overshot.json, merged into
    MillViews' parts), the winch's (assets/models/power_models_winch.json, merged into
    DriveViews'), the items on the ground (assets/models/voxel_items_water_mill.json) and the
    item icons."""
    from mill_art import part_entry, toned
    mill = {"_about": "Placed models of the big water mill's overshot wheel (automation step 3, slice 2; OvershotWheels), merged into mill_models.json's parts by MillViews. The wheel is about its hub; the house, flume segment, leg and gate about their own origins (see OvershotViews). Made by tools/items/water_mill_art.py; regenerate, don't hand-edit."}
    for k, g in {"overshot.wheel": overshot_wheel(), "overshot.house": house_part(), "overshot.flume": flume_segment(),
                 "overshot.leg": flume_leg(), "overshot.gate": spill_gate()}.items():
        g = coarse(g)
        mill[k] = part_entry(g)
        print("part", k, len(g.c), "cells")
    write_lines("assets/models/mill_models_overshot.json", mill)
    power = {"_about": "Placed models of the powered winch (automation step 3, slice 2; Winches), merged into power_models.json's parts by DriveViews; the drum about its axle. Made by tools/items/water_mill_art.py; regenerate, don't hand-edit."}
    power["winch.frame"] = part_entry(winch_frame_part())
    power["winch.drum"] = part_entry(winch_drum())
    power["_pivots"] = {"winch.drum": [0, DRUM_Y, 0]}
    write_lines("assets/models/power_models_winch.json", power)
    wheel_kit = merge_cells([(_lift(overshot_wheel(), HUB_Y), (0, 0, 0)), (wheelhouse(), (0, 0, 0))])
    winch_kit = merge_cells([(winch_frame_part(), (0, 0, 0)), (_lift(winch_drum(), DRUM_Y), (0, 0, 0))])
    kits = {"overshot_wheel": centred(scaled(wheel_kit, 0.22, 0.03)), "powered_winch": centred(scaled(winch_kit, 0.6, 0.03))}
    ground = {"_about": "Cell models of the big water mill's items lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/water_mill_art.py; regenerate, don't hand-edit."}
    for k, d in kits.items():
        ground[k] = {"v": d["v"], "o": [round(x, 4) for x in d["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in d["c"]], "src": "tools/items/water_mill_art.py"}
    write_lines("assets/models/voxel_items_water_mill.json", ground)
    for k, d in kits.items():
        voxel_icons.render(d, lay=False).save("assets/textures/items/%s.png" % k)
        print("icon", k, len(d["c"]), "cells")


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        main()
