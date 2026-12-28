"""Voxel art for automation step 3's first machine, the grindstone (asked for by Block,
2026-12-28; questions 100807 and 101917, docs/roadmap/automation.md):
- the treadle grindstone, before mills: a sandstone wheel on a wooden axle over a water
  trough, in a four-legged frame; a foot treadle turns it through a crank and a rod, and a
  handle on the other end lets a second person crank it by hand;
- the powered grindstone, with copper: a bigger wheel in a heavier frame over its trough,
  belted up from a pulley on a drive shaft stub at the drive's height, so a mill turns it.
Sharpening stays in the player's hands on both: hold a worn tool to the turning stone.

Drawn in the blocky style of tools/items/power_art.py and drive_parts_art.py, whose helpers
this reuses.
Block's look at the preview (previews/automation/grindstone_v1.png): "grindsone good" (2026-12-28).
Run from the repository root: python3 -I -B tools/items/grindstone_art.py writes the placed parts,
the ground models and the icons; --preview DIR writes DIR/grindstone_v1.png instead.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons  # noqa: E402
from mill_art import Grid, PLANK, PLANK_D, POST, AXLE, merge_cells, centred  # noqa: E402
from power_art import SHAFT_Y, scaled, shaft_rod, bearings  # noqa: E402
from drive_parts_art import _disc_x, LEATHER, LEATHER_D, FLOOR, walker, SKIN, write_lines  # noqa: E402

V = 0.025
SAND = [(196, 168, 126), (188, 160, 118), (202, 175, 133), (182, 155, 115)]
SAND_D = [(160, 134, 98), (152, 127, 92)]
WATER = [(78, 104, 112), (72, 98, 106)]
COPPER = [(178, 104, 62), (168, 96, 56)]

# The treadle grindstone (stone age).
T_R = 0.30          # wheel radius: a 60 cm stone
T_W = 0.10          # its thickness
T_Y = 0.78          # axle height, a comfortable height to hold a tool to
# The powered grindstone (copper).
P_R = 0.42          # an 84 cm stone
P_W = 0.14
P_Y = 0.95


def _at(g, src, off):
    """Copy src's cells into g, moved by off (metres)."""
    for k, c in src.c.items():
        g.put_pt(((k[0] + 0.5) * src.v + off[0], (k[1] + 0.5) * src.v + off[1], (k[2] + 0.5) * src.v + off[2]), c)


def stone_wheel(r, w, axle_len):
    """A sandstone wheel about its hub, turning about X: a worn, slightly darker rim
    face, a wooden boss each side and the axle through it."""
    g = Grid(V)
    _disc_x(g, -w * 0.5, w * 0.5, r, SAND)
    _disc_x(g, -w * 0.5 - 0.04, -w * 0.5, 0.09, PLANK_D)
    _disc_x(g, w * 0.5, w * 0.5 + 0.04, 0.09, PLANK_D)
    g.box((-axle_len * 0.5, -0.03, -0.03), (axle_len * 0.5, 0.03, 0.03), AXLE)
    return g


def trough(x0, x1, z0, z1, y0, y1):
    """A plank water trough with water in it, under the stone so it runs wet."""
    g = Grid(V)
    g.box((x0, y0, z0), (x1, y1, z1), PLANK_D)
    g.clear((x0 + 0.03, y0 + 0.03, z0 + 0.03), (x1 - 0.03, y1 + 0.1, z1 - 0.03))
    g.box((x0 + 0.03, y0 + 0.03, z0 + 0.03), (x1 - 0.03, y1 - 0.05, z1 - 0.03), WATER)
    return g


def treadle_frame():
    """Four splayed legs, two side rails carrying the axle's bearings, the trough
    between them and the treadle board hinged at the back (the wheel, crank and rod
    are their own parts, since they move)."""
    g = Grid(V)
    for x in (-0.26, 0.2):
        for z in (-0.32, 0.26):
            g.box((x, 0.0, z), (x + 0.06, T_Y + 0.02, z + 0.06), POST)
        g.box((x, T_Y - 0.06, -0.34), (x + 0.06, T_Y + 0.02, 0.34), PLANK_D)   # side rail
        g.box((x - 0.01, T_Y + 0.02, -0.05), (x + 0.07, T_Y + 0.08, 0.05), PLANK_D)   # bearing cap
        g.box((x, 0.18, -0.32), (x + 0.06, 0.24, 0.32), POST)   # low rail
    g.box((-0.26, 0.18, -0.32), (0.26, 0.24, -0.26), POST)   # back stretcher, the treadle's hinge
    for z in (-0.2, 0.14):   # cross bars carrying the trough just under the stone
        g.box((-0.26, T_Y - T_R - 0.14, z), (0.26, T_Y - T_R - 0.09, z + 0.06), POST)
    _at(g, trough(-0.16, 0.16, -0.24, 0.24, T_Y - T_R - 0.09, T_Y - T_R + 0.07), (0, 0, 0))
    return g


def treadle_board(down=0.0):
    """The foot treadle: a board from its hinge at the back stretcher out the front,
    `down` lowering its front end (metres)."""
    g = Grid(V)
    g.rod((0.3, 0.21, -0.3), (0.3, 0.12 - down, 0.42), 0.035, PLANK)
    g.box((0.24, 0.1 - down, 0.34), (0.38, 0.14 - down, 0.46), PLANK)   # the foot plate
    return g


def treadle_crank(a=0.0):
    """The crank on the axle's east end at angle a, its pin and the rod down to the
    treadle's front."""
    g = Grid(V)
    px, py, pz = 0.3, T_Y + 0.1 * math.cos(a), 0.1 * math.sin(a)
    g.box((0.27, T_Y - 0.03, -0.03), (0.33, T_Y + 0.03, 0.03), AXLE)
    g.rod((0.3, T_Y, 0.0), (px, py, pz), 0.025, PLANK_D)
    g.rod((px, py, pz), (0.3, 0.14, 0.38), 0.018, POST)
    return g


def hand_crank():
    """A plain hand crank on the axle's west end, for a helper to turn it by hand."""
    g = Grid(V)
    g.box((-0.33, T_Y - 0.03, -0.03), (-0.27, T_Y + 0.03, 0.03), AXLE)
    g.box((-0.34, T_Y - 0.02, -0.02), (-0.31, T_Y + 0.16, 0.02), PLANK_D)
    g.box((-0.44, T_Y + 0.13, -0.02), (-0.31, T_Y + 0.17, 0.02), PLANK)
    return g


def treadle_grindstone(a=0.6, down=0.0):
    return [(treadle_frame(), (0, 0, 0)), (stone_wheel(T_R, T_W, 0.56), (0, T_Y, 0)),
            (treadle_board(down), (0, 0, 0)), (treadle_crank(a), (0, 0, 0)), (hand_crank(), (0, 0, 0))]


def powered_frame():
    """A heavy box frame over a long trough, the stone's bearings on its top rails, a
    bearing post at the drive's height for the shaft stub out to the block's edge."""
    g = Grid(V)
    for x in (-0.3, 0.22):
        for z in (-0.42, 0.34):
            g.box((x, 0.0, z), (x + 0.08, P_Y + 0.02, z + 0.08), POST)
        g.box((x, P_Y - 0.08, -0.44), (x + 0.08, P_Y + 0.02, 0.44), PLANK_D)
        g.box((x - 0.01, P_Y + 0.02, -0.06), (x + 0.09, P_Y + 0.09, 0.06), PLANK_D)
        g.box((x, 0.0, -0.44), (x + 0.08, 0.08, 0.44), POST)   # sill
    for z in (-0.3, 0.22):   # cross bars carrying the trough just under the stone
        g.box((-0.3, P_Y - P_R - 0.16, z), (0.3, P_Y - P_R - 0.1, z + 0.08), POST)
    _at(g, trough(-0.2, 0.2, -0.32, 0.32, P_Y - P_R - 0.1, P_Y - P_R + 0.08), (0, 0, 0))
    g.box((0.44, 0.0, -0.05), (0.5, SHAFT_Y - 0.04, 0.05), POST)   # the stub's bearing post
    return g


def pulley(r, w, col=None):
    """A small wooden pulley about its hub, turning about X, with a raised rim each side."""
    g = Grid(V)
    _disc_x(g, -w * 0.5, w * 0.5, r, col or PLANK, PLANK_D)
    _disc_x(g, -w * 0.5 - 0.015, -w * 0.5, r + 0.02, PLANK_D)
    _disc_x(g, w * 0.5, w * 0.5 + 0.015, r + 0.02, PLANK_D)
    return g


def powered_wheel():
    """The powered stone with its axle running east to a pulley over the stub's."""
    g = stone_wheel(P_R, P_W, 0.84)
    _at(g, pulley(0.12, 0.05), (0.38, 0.0, 0.0))
    return g


def powered_stub():
    """The drive shaft stub at the drive's height, out to the block's east edge, with
    its small pulley (the stone turns faster than the shaft)."""
    g = Grid(V)
    g.box((0.32, -0.04, -0.04), (0.5, 0.04, 0.04), AXLE)
    _at(g, pulley(0.07, 0.05), (0.38, 0.0, 0.0))
    return g


def powered_belt():
    """The short leather belt from the stub's pulley up to the stone's."""
    g = Grid(V)
    for side in (1.0, -1.0):   # the two strands, on the pulleys' front and back
        g.rod((0.38, SHAFT_Y, side * 0.08), (0.38, P_Y, side * 0.13), 0.016, LEATHER)
    g.box((0.36, P_Y + 0.12, -0.04), (0.4, P_Y + 0.145, 0.04), LEATHER_D)   # over the top
    g.box((0.36, SHAFT_Y - 0.095, -0.03), (0.4, SHAFT_Y - 0.07, 0.03), LEATHER_D)   # and under
    return g


def powered_grindstone():
    return [(powered_frame(), (0, 0, 0)), (powered_wheel(), (0, P_Y, 0)),
            (powered_stub(), (0, SHAFT_Y, 0)), (powered_belt(), (0, 0, 0))]


def held_axe():
    """A worn ground stone axe held across the stone, its edge on the rim's top front
    and its haft back to the hands, for the preview."""
    g = Grid(V)
    g.rod((0.0, T_Y + 0.25, 0.62), (0.0, T_Y + 0.27, 0.22), 0.02, POST)
    g.box((-0.035, T_Y + 0.21, 0.17), (0.035, T_Y + 0.34, 0.25), [(108, 110, 104), (98, 100, 94)])
    return g


def sharpener():
    """The walker figure, at this sheet's cell size, its arms forward to the haft."""
    w = scaled(walker(), 1.0, V)
    w.clear((-0.3, 0.9, -0.12), (-0.19, 1.5, 0.12))
    w.clear((0.19, 0.9, -0.12), (0.3, 1.5, 0.12))
    for x in (-0.24, 0.24):
        w.rod((x, 1.4, 0.0), (x * 0.3, T_Y + 0.26, -0.18), 0.04, SKIN)
    return w


# --- preview ----------------------------------------------------------------------

def floor_slab(x0, x1, z0, z1, y=0.0):
    g = Grid(V)
    g.box((x0, y - 0.05, z0), (x1, y, z1), FLOOR)
    return g


def preview(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    sheet = Image.new("RGBA", (1800, 1300), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)

    def put(parts, at, size, label, yaw=35, pitch=24):
        im = voxel_icons.render(centred(merge_cells(parts)), size=size, ss=2, yaw=math.radians(yaw), pitch=math.radians(pitch), lay=False, margin=0.05)
        sheet.alpha_composite(im, at)
        dr.text((at[0] + 10, at[1] - 16), label, fill=(40, 32, 24, 255))

    put(treadle_grindstone(), (20, 40), 560, "Treadle grindstone (stone age): sandstone wheel over a water trough", yaw=40, pitch=24)
    put(treadle_grindstone(a=2.6, down=0.07), (600, 40), 560, "The same from the treadle side, treadle pressed", yaw=140, pitch=20)

    scene = treadle_grindstone() + [(sharpener(), (0.0, 0.0, 0.8)), (held_axe(), (0, 0, 0)),
                                    (floor_slab(-0.8, 0.8, -0.6, 1.0), (0, 0, 0))]
    put(scene, (1180, 40), 600, "Holding a worn axe to the turning stone, for scale", yaw=60, pitch=18)

    put(powered_grindstone() + [(scaled(shaft_rod(), 1.0, V), (1.0, SHAFT_Y, 0)), (bearings(Grid(V)), (1.0, 0, 0))],
        (20, 660), 600, "Powered grindstone (copper): belted up from a drive shaft", yaw=50, pitch=22)
    put(powered_grindstone(), (640, 660), 560, "Powered grindstone from the belt side", yaw=-35, pitch=20)

    # Icons, at item size.
    icons = [("Treadle grindstone", treadle_grindstone()), ("Powered grindstone", powered_grindstone())]
    x = 1260
    for name, parts in icons:
        im = voxel_icons.render(centred(scaled(merge_cells(parts), 0.5, 0.03)), lay=False)
        im = im.resize((192, 192), Image.NEAREST)
        sheet.alpha_composite(im, (x, 760))
        dr.text((x + 10, 744), name + " (icon)", fill=(40, 32, 24, 255))
        x += 260

    path = os.path.join(out_dir, "grindstone_v1.png")
    sheet.save(path)
    print("preview", path)


def _shift(g, dy):
    """g's cells moved down by dy metres (a turning part about its hub)."""
    out = Grid(g.v)
    _at(out, g, (0.0, -dy, 0.0))
    return out


REST = 0.6   # the treadle crank's angle at rest, where the frame's rod meets it


def treadle_wheel_part():
    """The treadle stone with its crank arm and hand crank, about its hub."""
    g = stone_wheel(T_R, T_W, 0.56)
    _at(g, _shift(treadle_crank(REST), T_Y), (0, 0, 0))
    _at(g, _shift(hand_crank(), T_Y), (0, 0, 0))
    g.clear((0.25, -T_Y, -1.0), (0.35, -0.02, 1.0))   # the rod stays with the frame
    return g


def treadle_frame_part():
    """The frame, the treadle board and the rod (still while the stone turns)."""
    g = treadle_frame()
    _at(g, treadle_board(), (0, 0, 0))
    rod = treadle_crank(REST)
    rod.clear((0.2, T_Y - 0.04, -0.2), (0.4, T_Y + 0.2, 0.2))
    _at(g, rod, (0, 0, 0))
    return g


def powered_frame_part():
    g = powered_frame()
    _at(g, powered_belt(), (0, 0, 0))
    return g


def main():
    """The placed parts (assets/models/power_models_grindstone.json, merged into
    DriveViews' parts), the items on the ground (assets/models/voxel_items_grindstone.json)
    and the item icons."""
    from mill_art import part_entry, toned
    parts = {
        "grind.treadle.frame": treadle_frame_part(), "grind.treadle.wheel": treadle_wheel_part(),
        "grind.powered.frame": powered_frame_part(), "grind.powered.wheel": powered_wheel(), "grind.powered.stub": powered_stub(),
    }
    models = {"_about": "Placed models of automation step 3's grindstones (the treadle grindstone and the powered grindstone; Grindstones), merged into power_models.json's parts by DriveViews; cells in voxel_icons' format, each part about its pivot. Made by tools/items/grindstone_art.py; regenerate, don't hand-edit."}
    for k, g in parts.items():
        models[k] = part_entry(g)
    models["_pivots"] = {"grind.treadle.wheel": [0, T_Y, 0], "grind.powered.wheel": [0, P_Y, 0], "grind.powered.stub": [0, SHAFT_Y, 0]}
    write_lines("assets/models/power_models_grindstone.json", models)
    for k, g in parts.items():
        print("part", k, len(g.c), "cells")
    whole = {"treadle_grindstone": merge_cells(treadle_grindstone()), "grindstone": merge_cells(powered_grindstone())}
    kits = {k: centred(scaled(g, 0.5, 0.03)) for k, g in whole.items()}
    ground = {"_about": "Cell models of the grindstone items lying on the ground, in voxelized.json's format (standing, no lie), merged by VoxelItems. Colours toned as VoxelShapes tones placed pieces. Made by tools/items/grindstone_art.py; regenerate, don't hand-edit."}
    for k, d in kits.items():
        ground[k] = {"v": d["v"], "o": [round(x, 4) for x in d["o"]], "c": [c[:3] + list(toned(c[3:6])) for c in d["c"]], "src": "tools/items/grindstone_art.py"}
    write_lines("assets/models/voxel_items_grindstone.json", ground)
    for k, d in kits.items():
        voxel_icons.render(d, lay=False).save("assets/textures/items/%s.png" % k)
        print("icon", k, len(d["c"]), "cells")


if __name__ == "__main__":
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1])
    else:
        main()
