"""Voxel art for acid weed (Desmarestia), part of the sea food that poisons
you (asked for by Kyle, 2026-12-24).

- Voxel models of the plant (plant.acid_weed_<stage>_<n>, young and mature):
  a bushy olive-brown weed from a small holdfast, its main stems branching
  again and again into fine side shoots, merged into
  assets/models/voxel_plants.json (one entry a line; every other entry kept).
  Its far sprites come from tools/plants/far_sprites.py afterwards.
- A box model of the cut weed lying on the ground, merged into
  assets/models/voxel_items_sea.json (every other entry kept), and its 64 px
  icon.

Run from the repository root:
    python3 -I tools/items/acid_weed_art.py PREVIEW_DIR   (pictures only)
    python3 -I tools/items/acid_weed_art.py --write
    python3 -I tools/plants/far_sprites.py acid_weed
then `godot --headless --path . --import`.
"""
import json
import math
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "plants"))
import voxel_icons  # noqa: E402
from plants_voxel import Grid, dirv  # noqa: E402
from sea_life_art import boxes_to_cells, PLANTS, SEA, ITEMS, frond_pile  # noqa: E402

# Desmarestia: olive to yellow-brown, the young shoot tips paler.
WEED = [(108, 92, 40), (96, 82, 34), (120, 104, 46)]
WEED_TIP = [(150, 132, 62), (140, 122, 56)]
HOLD = [(70, 58, 30), (62, 52, 26)]
STAGES = ("young", "mature")


def _branch(g, p, yaw, pitch, length, depth):
    """A stem from p, sending off side shoots right and left along it."""
    tip = (p[0] + dirv(yaw, pitch)[0] * length, p[1] + dirv(yaw, pitch)[1] * length, p[2] + dirv(yaw, pitch)[2] * length)
    g.line(p, tip, WEED if depth > 0 else WEED_TIP)
    if depth <= 0:
        return
    n = 3 + depth
    for k in range(1, n):
        t = k / float(n)
        at = (p[0] + (tip[0] - p[0]) * t, p[1] + (tip[1] - p[1]) * t, p[2] + (tip[2] - p[2]) * t)
        side = 1.0 if k % 2 else -1.0
        _branch(g, at, yaw + side * g.r.uniform(0.7, 1.1), pitch - g.r.uniform(0.1, 0.35), length * g.r.uniform(0.28, 0.4), depth - 1)


def acid_weed(stage, var):
    g = Grid(0.025, 5130 + var)
    for a in range(5):
        aa = a * math.tau / 5 + g.r.uniform(-0.3, 0.3)
        g.line((0, 0, 0), (math.cos(aa) * 0.06, 0.0, math.sin(aa) * 0.06), HOLD)
    tall = 0.45 if stage == "young" else 1.1
    n = 1 if stage == "young" else 2 + var % 2
    for k in range(n):
        yaw = g.r.uniform(0, math.tau)
        _branch(g, (0, 0.02, 0), yaw, math.radians(g.r.uniform(66, 80)), tall * g.r.uniform(0.85, 1.1), 2 if stage == "young" else 3)
    return g


def write_plants():
    with open(PLANTS) as f:
        data = json.load(f)
    for k in [k for k in data if k.startswith("plant.acid_weed_")]:
        del data[k]
    for st in STAGES:
        for var in (1, 2):
            data["plant.acid_weed_%s_%d" % (st, var)] = acid_weed(st, var).entry()
    with open(PLANTS, "w") as f:
        f.write("{\n")
        keys = list(data.keys())
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


def items():
    return {"acid_weed": frond_pile(WEED + WEED_TIP, 5131, n=8, length=11, width=1, h=3)}


def write_items():
    it = items()
    with open(SEA) as f:
        data = json.load(f)
    data.update(it)
    with open(SEA, "w") as f:
        f.write("{\n")
        keys = list(data)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(data[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    for k, bx in it.items():
        voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(38)).save(ITEMS + k + ".png")


def previews(out_dir):
    os.makedirs(out_dir, exist_ok=True)
    tiles = []
    for st in STAGES:
        for var in (1, 2):
            tiles.append(voxel_icons.render(acid_weed(st, var).entry(), size=400, ss=2, lay=False, pitch=math.radians(20)))
    tiles.append(voxel_icons.render(boxes_to_cells(items()["acid_weed"]), size=400, ss=2, lay=False, pitch=math.radians(38)))
    s = Image.new("RGBA", (400 * len(tiles), 400), (64, 92, 100, 255))
    for i, im in enumerate(tiles):
        s.alpha_composite(im, (i * 400, 0))
    s.convert("RGB").save(os.path.join(out_dir, "acid_weed.jpg"), quality=92)


def main():
    if len(sys.argv) > 1 and sys.argv[1] != "--write":
        previews(sys.argv[1])
        print("previews written to", sys.argv[1])
        return
    write_plants()
    write_items()
    print("acid weed art written")


if __name__ == "__main__":
    main()
