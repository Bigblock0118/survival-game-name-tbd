"""Voxel art for automation step 2, the drive parts (asked for by Block, 2026-12-28;
questions 100805 and 100806, docs/roadmap/automation.md):
- a leather belt between two pulleys (Block, question 1525 (c)), flatter and wider
  than the rope belt;
- an upright shaft standing in a bearing frame, and the crown gear that turns a
  level shaft's power up or down it (a pegged crown wheel meshing a lantern pinion);
- a flywheel: a heavy wheel with a stone-weighted rim on a shaft between bearings;
- the full-bin trip: a clutch whose long lever ends in a weighing board under a store,
  with a counterweight, so a full store throws the clutch out;
- the treadwheel: a 3 m wheel a person walks inside, its axle in two A-frames, a cog on
  the axle driving a lantern on a shaft at the drive's height.

Drawn in the blocky style of tools/items/power_art.py, whose helpers this reuses.
Run from the repository root: python3 -I -B tools/items/drive_parts_art.py writes the placed
parts, the ground models and the icons; --preview DIR writes DIR/drive_parts_v1.png instead.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402
from mill_art import Grid, PLANK, PLANK_D, POST, AXLE, STONE, STONE_D, merge_cells, centred  # noqa: E402
from power_art import SHAFT_Y, ROPE, bearings, shaft_rod, pulley_wheel, scaled  # noqa: E402

V = 0.05
LEATHER = [(132, 84, 52), (124, 78, 48), (140, 90, 56)]
LEATHER_D = [(104, 64, 40)]
IRON = [(70, 66, 62), (78, 74, 70)]
FLOOR = [(150, 120, 82), (142, 113, 77), (158, 127, 87)]
SKIN = [(206, 160, 124)]
TUNIC = [(120, 110, 84), (112, 102, 78)]


def _disc_x(g, x0, x1, r, col, rim=None, r0=0.0, rim_w=None):
    """A disc (or ring from r0) across the X axis, from x0 to x1, about y=z=0."""
    rim_w = rim_w if rim_w is not None else g.v * 1.5
    n = int(math.ceil(r / g.v)) + 1
    x = x0
    while x < x1 - 1e-6:
        for j in range(-n, n):
            for k in range(-n, n):
                y, z = (j + 0.5) * g.v, (k + 0.5) * g.v
                d = math.hypot(y, z)
                if r0 <= d <= r:
                    g.put_pt((x + g.v * 0.5, y, z), rim if rim is not None and d > r - rim_w else col)
        x += g.v


def _disc_y(g, y0, y1, r, col, rim=None, r0=0.0):
    """A disc (or ring) across the Y axis, from y0 to y1, about x=z=0."""
    n = int(math.ceil(r / g.v)) + 1
    y = y0
    while y < y1 - 1e-6:
        for i in range(-n, n):
            for k in range(-n, n):
                x, z = (i + 0.5) * g.v, (k + 0.5) * g.v
                d = math.hypot(x, z)
                if r0 <= d <= r:
                    g.put_pt((x, y + g.v * 0.5, z), rim if rim is not None and d > r - g.v * 1.5 else col)
        y += g.v


# --- leather belt (Block, question 1525 (c)) --------------------------------------

def leather_segment():
    """A metre of flat leather belt along +Z from the origin, its stitched joint
    a darker band (the view stretches it to length, like the rope)."""
    g = Grid(0.025)
    g.box((-0.06, -0.0125, 0.0), (0.06, 0.0125, 1.0), LEATHER)
    g.box((-0.06, -0.0125, 0.45), (0.06, 0.0125, 0.5), LEATHER_D)
    return g


def belt_run(seg, length, y_a, y_b, x=0.0):
    """Two strands of `seg` from a pulley at z=0 to one at z=length, top and bottom."""
    parts = []
    for dy in (0.3, -0.3):
        st = Grid(seg.v)
        for k, col in seg.c.items():
            z = (k[2] + 0.5) * seg.v * length
            y = y_a + (y_b - y_a) * (z / length) + dy
            st.put_pt(((k[0] + 0.5) * seg.v + x, (k[1] + 0.5) * seg.v + y, z), col)
            st.put_pt(((k[0] + 0.5) * seg.v + x, (k[1] + 0.5) * seg.v + y, z + seg.v * 0.5), col)
        parts.append((st, (0, 0, 0)))
    return parts


# --- upright shaft and crown gear -------------------------------------------------

def upright_frame():
    """A block-tall upright post frame with two bearing collars holding a shaft
    standing up its middle (the shaft is its own part)."""
    g = Grid(V)
    g.box((-0.45, 0.0, -0.45), (-0.35, 1.0, -0.35), POST)
    g.box((0.35, 0.0, -0.45), (0.45, 1.0, -0.35), POST)
    for y in (0.15, 0.85):
        g.box((-0.45, y, -0.45), (0.45, y + 0.08, -0.35), PLANK_D)
        g.box((-0.1, y, -0.35), (0.1, y + 0.08, 0.1), PLANK_D)   # collar arm
        g.box((-0.12, y - 0.02, -0.12), (0.12, y + 0.1, 0.12), PLANK_D)
    return g


def upright_rod():
    """A block of eight-sided shaft standing up, with a peg so it shows turning."""
    g = Grid(V)
    g.box((-0.08, 0.0, -0.08), (0.08, 1.0, 0.08), AXLE)
    g.box((0.08, 0.45, -0.03), (0.12, 0.55, 0.03), PLANK)
    return g


def crown_frame():
    """The crown gear's frame: a low box frame carrying the level shaft's bearing
    and the upright shaft's step bearing."""
    g = Grid(V)
    for x in (-0.45, 0.35):
        for z in (-0.45, 0.35):
            g.box((x, 0.0, z), (x + 0.1, 0.95, z + 0.1), POST)
    g.box((-0.45, 0.0, -0.45), (0.45, 0.06, 0.45), PLANK_D)
    g.box((0.35, 0.88, -0.45), (0.45, 0.95, 0.45), PLANK_D)
    g.box((-0.45, 0.88, -0.06), (0.45, 0.95, 0.06), PLANK_D)   # the upright's top bearing beam
    g.box((-0.1, 0.06, -0.1), (0.1, 0.12, 0.1), PLANK_D)      # step bearing
    g.box((-0.45, SHAFT_Y - 0.12, -0.12), (-0.35, SHAFT_Y + 0.12, 0.12), PLANK_D)   # level shaft bearing
    return g


def crown_wheel():
    """A crown wheel lying flat on the upright shaft (about its hub): a plank disc
    with pegs standing down round its rim to mesh the lantern."""
    g = Grid(V)
    _disc_y(g, 0.0, 0.08, 0.34, PLANK, PLANK_D)
    for n in range(12):
        a = n * math.tau / 12
        x, z = 0.28 * math.cos(a), 0.28 * math.sin(a)
        g.box((x - 0.025, -0.12, z - 0.025), (x + 0.025, 0.0, z + 0.025), POST)
    g.box((-0.08, -0.5, -0.08), (0.08, 0.4, 0.08), AXLE)   # its stub of upright shaft
    return g


def lantern_pinion():
    """A lantern pinion on the level shaft (about its hub): two small discs with
    staves between them, turning about X."""
    g = Grid(V)
    for x in (-0.12, 0.07):
        _disc_x(g, x, x + 0.05, 0.13, PLANK_D)
    for n in range(8):
        a = n * math.tau / 8
        g.box((-0.07, 0.1 * math.cos(a) - 0.02, 0.1 * math.sin(a) - 0.02), (0.07, 0.1 * math.cos(a) + 0.02, 0.1 * math.sin(a) + 0.02), POST)
    g.box((-0.5, -0.06, -0.06), (-0.12, 0.06, 0.06), AXLE)
    return g


def crown_gear():
    """The whole crown gear as it stands, for the preview."""
    return [(crown_frame(), (0, 0, 0)), (crown_wheel(), (0, SHAFT_Y + 0.13, 0)), (lantern_pinion(), (-0.2, SHAFT_Y, 0))]


# --- flywheel ---------------------------------------------------------------------

def flywheel_wheel():
    """A heavy wheel about its hub turning about X: oak spokes and a rim set with
    stone blocks, as near the ground as a shaft at drive height allows."""
    g = Grid(V)
    _disc_x(g, -0.1, 0.1, 0.44, PLANK, STONE, r0=0.3, rim_w=0.1)
    for n in range(6):
        a = n * math.tau / 6
        g.rod((0.0, 0.0, 0.0), (0.0, 0.32 * math.cos(a), 0.32 * math.sin(a)), 0.035, PLANK_D)
    _disc_x(g, -0.12, 0.12, 0.1, PLANK_D)
    for n in range(8):
        a = n * math.tau / 8 + 0.2
        y, z = 0.38 * math.cos(a), 0.38 * math.sin(a)
        g.box((0.1, y - 0.04, z - 0.04), (0.14, y + 0.04, z + 0.04), STONE_D)   # iron-strapped stones showing on its face
    return g


def flywheel():
    return [(bearings(Grid(V)), (0, 0, 0)), (scaled(shaft_rod(), 1.0, V), (0, SHAFT_Y, 0)), (flywheel_wheel(), (0.0, SHAFT_Y, 0))]


# --- full-bin trip ----------------------------------------------------------------
# A clutch (the game's own clutch halves, power_art.py) whose sliding half is
# worked by a long weighted lever instead of a hand lever: the lever's pivot
# post stands beside the collar, its long arm runs out along local +Z under
# the next block to a weighing board the store stands on, and a stone on its
# short arm holds the clutch in. A full store presses the board down
# (the lever turns TRIP_TIP about X at its pivot) and draws the clutch out.

TRIP_PIVOT = (0.1, 0.45, 0.32)
TRIP_TIP = 0.07   # radians the lever turns when the store is full (DriveViews.TRIP_TIP)


def trip_frame():
    """The clutch's bearings and the lever's pivot post with its pin."""
    g = bearings(Grid(V))
    px, py, pz = TRIP_PIVOT
    g.box((px - 0.12, 0.0, pz - 0.1), (px + 0.12, 0.05, pz + 0.1), POST)   # the post's foot
    for dx in (-0.06, 0.04):
        g.box((px + dx, 0.05, pz - 0.04), (px + dx + 0.03, py + 0.06, pz + 0.04), PLANK_D)   # its two cheeks
    g.box((px - 0.07, py - 0.02, pz - 0.02), (px + 0.08, py + 0.02, pz + 0.02), IRON)    # the pin
    return g


def trip_lever():
    """The lever about its pin (origin): the long arm down and out to the
    weighing board under the next block, the short arm back over the collar
    with its stone counterweight."""
    g = Grid(V)
    g.rod((0.0, 0.0, 0.0), (0.0, -0.3, 0.62), 0.025, PLANK_D)
    g.box((-0.4, -0.36, 0.55), (0.4, -0.31, 1.15), PLANK)                 # the weighing board
    g.box((-0.4, -0.36, 0.55), (0.4, -0.31, 0.6), PLANK_D)
    g.box((-0.4, -0.36, 1.1), (0.4, -0.31, 1.15), PLANK_D)
    g.rod((0.0, 0.0, 0.0), (-0.05, 0.08, -0.18), 0.025, PLANK_D)
    g.box((-0.12, 0.04, -0.26), (0.02, 0.16, -0.14), STONE)               # the counterweight
    return g


def trip(full=False):
    """The whole trip as it stands, for the preview and its item."""
    import power_art as pa
    tip = TRIP_TIP if full else 0.0
    out = [(trip_frame(), (0, 0, 0)), (scaled(pa.clutch_rod(), 1.0, V), (0, SHAFT_Y, 0)), (scaled(pa.clutch_shaft(), 1.0, V), (0, SHAFT_Y, 0)),
           (scaled(pa.clutch_collar(), 1.0, V), (pa.GAP_X + (pa.COLLAR_OUT if full else pa.COLLAR_IN), SHAFT_Y, 0)),
           (pa.tilted_x(trip_lever(), tip), TRIP_PIVOT)]
    return out


def store_bin(full=False):
    """A plank bin on the weighing board, for the preview (any store will do)."""
    g = Grid(V)
    b0 = 0.14 - (TRIP_TIP * 0.85 if full else 0.0)
    for x0, x1, z0, z1 in ((-0.35, 0.35, 0.9, 0.95), (-0.35, 0.35, 1.4, 1.45), (-0.35, -0.3, 0.9, 1.45), (0.3, 0.35, 0.9, 1.45)):
        g.box((x0, b0, z0), (x1, b0 + 0.5, z1), PLANK)
    g.box((-0.3, b0, 0.95), (0.3, b0 + (0.5 if full else 0.12), 1.4), [(196, 168, 102), (186, 158, 94)])
    return g


# --- treadwheel (Block, question 100805 (a)) --------------------------------------
# A 3 m wheel a person walks inside, its axle across the block (along local X) in
# two A-frames at 1.6 m; a big pegged cog on the axle's east end turns a lantern
# on a short shaft at the drive's height, which leaves the block at +X (and the
# axle's west end at -X), so a shaft laid at either end takes the power.

TREAD_R = 1.5
TREAD_Y = 1.6
TREAD_W = 0.7
COG_R = 0.78
LANTERN_R = 0.3


def tread_frame():
    """Two A-frames carrying the wheel's axle, a sill under each, the lantern
    and its short drive shaft at drive height (still: only the wheel turns)."""
    g = Grid(V)
    for x in (-0.5, 0.36):
        g.rod((x + 0.025, 0.0, -0.9), (x + 0.025, TREAD_Y, 0.0), 0.04, POST)
        g.rod((x + 0.025, 0.0, 0.9), (x + 0.025, TREAD_Y, 0.0), 0.04, POST)
        g.box((x - 0.02, 0.0, -1.0), (x + 0.07, 0.08, 1.0), POST)
        g.box((x - 0.03, TREAD_Y - 0.1, -0.1), (x + 0.08, TREAD_Y + 0.05, 0.1), PLANK_D)
    g.box((-0.5, 0.0, -1.0), (0.45, 0.06, -0.94), POST)   # sills tying the frames
    g.box((-0.5, 0.0, 0.94), (0.45, 0.06, 1.0), POST)
    for x in (0.42, 0.47):   # the lantern's two discs, at drive height under the cog
        _disc_x_at(g, x, x + 0.03, LANTERN_R, PLANK_D, SHAFT_Y)
    for n in range(10):
        a = n * math.tau / 10
        y, z = SHAFT_Y + (LANTERN_R - 0.05) * math.cos(a), (LANTERN_R - 0.05) * math.sin(a)
        g.box((0.42, y - 0.02, z - 0.02), (0.5, y + 0.02, z + 0.02), POST)
    g.box((0.4, SHAFT_Y - 0.05, -0.05), (0.5, SHAFT_Y + 0.05, 0.05), AXLE)   # its stub, out to the block's edge
    g.box((-0.5, SHAFT_Y - 0.05, -0.05), (-0.45, SHAFT_Y + 0.05, 0.05), AXLE)
    return g


def _disc_x_at(g, x0, x1, r, col, yc):
    m = Grid(g.v)
    _disc_x(m, x0, x1, r, col)
    for k, c in m.c.items():
        g.put_pt(((k[0] + 0.5) * g.v, (k[1] + 0.5) * g.v + yc, (k[2] + 0.5) * g.v), c)


def tread_wheel():
    """The wheel about its hub, turning about X: two rims, spokes, treads across
    its inside, the axle through both A-frames and the pegged cog on its east end."""
    g = Grid(V)
    for x in (-TREAD_W * 0.5, TREAD_W * 0.5 - 0.06):
        _disc_x(g, x, x + 0.06, TREAD_R, PLANK_D, r0=TREAD_R - 0.12)
        for n in range(8):
            a = n * math.tau / 8
            g.rod((x + 0.03, 0.0, 0.0), (x + 0.03, (TREAD_R - 0.1) * math.cos(a), (TREAD_R - 0.1) * math.sin(a)), 0.03, POST)
    for n in range(28):
        a = n * math.tau / 28
        y, z = (TREAD_R - 0.1) * math.cos(a), (TREAD_R - 0.1) * math.sin(a)
        g.box((-TREAD_W * 0.5, y - 0.04, z - 0.04), (TREAD_W * 0.5, y + 0.04, z + 0.04), PLANK)
    g.box((-0.5, -0.07, -0.07), (0.46, 0.07, 0.07), AXLE)
    _disc_x(g, 0.42, 0.47, COG_R, PLANK, PLANK_D, r0=COG_R - 0.12)   # the cog: a rim on four arms
    for n in range(4):
        a = n * math.tau / 4 + 0.4
        g.rod((0.445, 0.0, 0.0), (0.445, (COG_R - 0.08) * math.cos(a), (COG_R - 0.08) * math.sin(a)), 0.03, PLANK_D)
    for n in range(24):
        a = n * math.tau / 24
        y, z = (COG_R - 0.02) * math.cos(a), (COG_R - 0.02) * math.sin(a)
        g.box((0.4, y - 0.02, z - 0.02), (0.5, y + 0.02, z + 0.02), POST)
    return g


def walker():
    """A blocky person 1.8 m tall, for scale, walking inside the wheel."""
    g = Grid(V)
    g.box((-0.15, 0.0, -0.05), (-0.03, 0.85, 0.07), TUNIC)
    g.box((0.03, 0.0, 0.0), (0.15, 0.85, 0.12), TUNIC)
    g.box((-0.2, 0.85, -0.1), (0.2, 1.45, 0.1), TUNIC)
    g.box((-0.12, 1.45, -0.1), (0.12, 1.75, 0.12), SKIN)
    g.box((-0.28, 0.95, -0.05), (-0.2, 1.45, 0.05), SKIN)
    g.box((0.2, 0.95, 0.0), (0.28, 1.45, 0.1), SKIN)
    return g


def treadwheel(with_walker=True):
    parts = [(tread_frame(), (0, 0, 0)), (tread_wheel(), (0, TREAD_Y, 0))]
    if with_walker:
        parts.append((walker(), (0.0, TREAD_Y - TREAD_R + 0.1, 0.0)))
    return parts


# --- preview ----------------------------------------------------------------------

def floor_slab(x0, x1, z0, z1, y):
    g = Grid(V)
    g.box((x0, y - 0.1, z0), (x1, y, z1), FLOOR)
    return g


def preview(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (1800, 1500), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)

    def put(parts, at, size, label, yaw=35, pitch=24):
        im = voxel_icons.render(centred(merge_cells(parts)), size=size, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
        sheet.alpha_composite(im, at)
        dr.text((at[0] + 10, at[1] - 16), label, fill=(40, 32, 24, 255))

    # Leather belt beside the rope belt, two pulleys 3 m apart.
    p = scaled(pulley_wheel(), 1.0, V)
    rope_seg = Grid(0.025)
    rope_seg.box((-0.03, -0.03, 0.0), (0.03, 0.03, 1.0), ROPE)
    belts = [(p, (0, 0, 0)), (p, (0, 0, 3.0))] + belt_run(rope_seg, 3.0, 0.0, 0.0)
    belts += [(p, (1.3, 0, 0)), (p, (1.3, 0, 3.0))] + belt_run(leather_segment(), 3.0, 0.0, 0.0, x=1.3)
    put(belts, (20, 40), 560, "Rope belt (left) and leather belt (right), 3 m between pulleys", yaw=60, pitch=30)

    # An upright run: a level shaft into a crown gear, up through a floor, a crown gear above.
    run = [(scaled(shaft_rod(), 1.0, V), (-1.0, SHAFT_Y, 0)), (bearings(Grid(V)), (-1.0, 0, 0))]
    run += crown_gear()
    run += [(upright_rod(), (0, 1.0, 0)), (upright_frame(), (0, 1.0, 0)), (floor_slab(-1.5, 1.5, -0.5, 0.5, 2.0), (0, 0, 0))]
    run += [(m, (o[0], o[1] + 2.0, o[2])) for m, o in crown_gear()] + [(scaled(shaft_rod(), 1.0, V), (1.0, 2.0 + SHAFT_Y, 0))]
    put(run, (600, 40), 560, "Upright shaft and crown gears: a level run up through a floor", yaw=30, pitch=18)

    put(crown_gear(), (1200, 40), 560, "Crown gear: pegged crown wheel over a lantern pinion", yaw=210, pitch=38)

    put(flywheel(), (20, 660), 440, "Flywheel: stone-weighted rim on a shaft", yaw=75, pitch=22)

    put(trip(False) + [(store_bin(False), (0, 0, 0))], (470, 660), 420, "Full-bin trip: store not full, clutch in", yaw=60, pitch=26)
    put(trip(True) + [(store_bin(True), (0, 0, 0))], (900, 660), 420, "Store full: board down, clutch thrown out", yaw=60, pitch=26)

    put(treadwheel(), (1300, 620), 480, "Treadwheel, 3 m, with a person for scale", yaw=70, pitch=12)
    put(treadwheel(False), (1300, 1080), 400, "Treadwheel from the drive side", yaw=210, pitch=20)

    path = os.path.join(out_dir, "drive_parts_v1.png")
    sheet.save(path)
    print("preview", path)


def belt_coil():
    """A leather drive belt rolled up, for its item: a flat coil of strap."""
    g = Grid(0.025)
    for turn in range(4):
        r0 = 0.05 + turn * 0.05
        for n in range(96):
            a = n * math.tau / 96
            g.box((r0 * math.cos(a) - 0.0125, 0.0, r0 * math.sin(a) - 0.0125), (r0 * math.cos(a) + 0.0125, 0.1, r0 * math.sin(a) + 0.0125), LEATHER if turn % 2 == 0 else LEATHER_D)
    g.box((0.2 - 0.0125, 0.0, 0.0), (0.2 + 0.0125, 0.1, 0.12), LEATHER)   # the loose end
    return g


def write_lines(path, d):
    import json
    with open(path, "w") as f:
        f.write("{\n")
        keys = list(d)
        for n, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(d[k], separators=(",", ":")), "," if n < len(keys) - 1 else ""))
        f.write("}\n")


def main():
    """The placed parts (assets/models/power_models_drive_parts.json, merged into
    DriveViews' parts), the items on the ground (assets/models/voxel_items_drive_parts.json)
    and the item icons."""
    from mill_art import part_entry, toned
    parts = {
        "belt.leather": leather_segment(),
        "upright.frame": upright_frame(), "upright.rod": upright_rod(),
        "crown.frame": crown_frame(), "crown.wheel": crown_wheel(), "crown.pinion": lantern_pinion(),
        "flywheel.wheel": flywheel_wheel(),
        "bintrip.frame": trip_frame(), "bintrip.lever": trip_lever(),
        "tread.frame": tread_frame(), "tread.wheel": tread_wheel(),
    }
    models = {"_about": "Placed models of automation step 2's drive parts (upright shaft, crown gear, flywheel, full-bin trip, treadwheel, leather belt; DriveParts, Treadwheels), merged into power_models.json's parts by DriveViews; cells in voxel_icons' format, each part about its pivot. Made by tools/items/drive_parts_art.py; regenerate, don't hand-edit."}
    for k, g in parts.items():
        models[k] = part_entry(g)
    models["_pivots"] = {"upright.rod": [0, 0, 0], "crown.wheel": [0, SHAFT_Y + 0.13, 0], "crown.pinion": [-0.2, SHAFT_Y, 0],
                         "flywheel.wheel": [0, SHAFT_Y, 0], "bintrip.lever": list(TRIP_PIVOT), "tread.wheel": [0, TREAD_Y, 0]}
    write_lines("assets/models/power_models_drive_parts.json", models)
    for k, g in parts.items():
        print("part", k, len(g.c), "cells")
    whole = {
        "upright_shaft": merge_cells([(upright_frame(), (0, 0, 0)), (upright_rod(), (0, 0, 0))]),
        "crown_gear": merge_cells(crown_gear()),
        "flywheel": merge_cells(flywheel()),
        "bin_trip": merge_cells(trip(False)),
        "treadwheel": merge_cells(treadwheel(False)),
    }
    sizes = {"upright_shaft": 0.5, "crown_gear": 0.5, "flywheel": 0.5, "bin_trip": 0.4, "treadwheel": 0.2}
    kits = {k: centred(scaled(g, sizes[k])) for k, g in whole.items()}
    kits["leather_drive_belt"] = centred(belt_coil())
    ground = {"_about": "Cell models of automation step 2's drive part items lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/drive_parts_art.py; regenerate, don't hand-edit."}
    for k, d in kits.items():
        ground[k] = {"v": d["v"], "o": [round(x, 4) for x in d["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in d["c"]], "src": "tools/items/drive_parts_art.py"}
    write_lines("assets/models/voxel_items_drive_parts.json", ground)
    for k, d in kits.items():
        voxel_icons.render(d, lay=False).save("assets/textures/items/%s.png" % k)
        print("icon", k, len(d["c"]), "cells")


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        main()
