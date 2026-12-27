"""The metal pick's head, curved (Block, 2026-12-27, on the iron tools preview: "the picks need
more realistic curve"): both arms of the head sweep down toward the haft as a real pick's do,
tapering to their points. Copper, bronze and iron picks share it (StoneLooks recolours it).

Writes, from one set of boxes in centimetres (y up, the haft standing, as CopperModels.BOXES):
  - `CopperModels.BOXES` lines for copper_pick and cast_pick_head, printed for pasting into
    scripts/entities/copper_models.gd (run with --print),
  - the ground boxes for both in assets/models/voxel_items.json (the pick lying, haft along x),
  - the 64x64 icons assets/textures/items/copper_pick.png and cast_pick_head.png.

Run from the repository root: python3 -I tools/items/pick_head_art.py [--print] [SHEET.png]
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

COLORS = {"cu": (193, 117, 68), "cu_d": (153, 86, 51), "cu_l": (224, 158, 102), "wood": (158, 122, 81), "cord": (163, 137, 96)}

# One arm of the head, from the eye out (z > 0): [z0, z1, y0, y1, half width, colour].
# Each step lower than the last: the arm curves down toward the haft.
ARM = [(3, 7, 55.0, 60.5, 1.8, "cu"), (7, 10, 55.0, 60.0, 1.7, "cu"), (10, 12.5, 54.7, 59.2, 1.5, "cu"),
       (12.5, 14.5, 54.2, 58.2, 1.3, "cu"), (14.5, 16, 54.0, 57.0, 1.0, "cu_l"), (16, 17, 54.0, 55.8, 0.6, "cu_l")]


def pick_boxes():
    out = [[-1.5, 0, -1.5, 1.5, 60, 1.5, "wood"], [-2, 51, -2, 2, 55, 2, "cord"], [-2.5, 54, -3, 2.5, 61, 3, "cu_d"]]
    for z0, z1, y0, y1, w, c in ARM:
        out.append([-w, y0, z0, w, y1, z1, c])
        out.append([-w, y0, -z1, w, y1, -z0, c])
    return out


def head_boxes():
    """The cast head lying on its side: the standing head turned so its height runs along x
    (x = 57.5 - y), the curve in the ground plane, 1.4 cm thick at most and 2 cm at the eye."""
    out = [[-3.5, 0, -3, 3.5, 2, 3, "cu_d"]]
    for z0, z1, y0, y1, w, c in ARM:
        t = round(min(1.4, w * 0.8), 2)
        out.append([57.5 - y1, 0, z0, 57.5 - y0, t, z1, c])
        out.append([57.5 - y1, 0, -z1, 57.5 - y0, t, -z0, c])
    return out


def lying(boxes):
    """Standing pick boxes (cm) to the ground model (m): haft along x, as voxel_items.json lays it."""
    out = []
    for x0, y0, z0, x1, y1, z1, c in boxes:
        r, g, b = COLORS[c]
        out.append([round(0.305 - y1 / 100.0, 4), round((x0 + 2.5) / 100.0, 4), round(z0 / 100.0, 4),
                    round(0.305 - y0 / 100.0, 4), round((x1 + 2.5) / 100.0, 4), round(z1 / 100.0, 4), r, g, b])
    return out


def flat(boxes):
    out = []
    for x0, y0, z0, x1, y1, z1, c in boxes:
        r, g, b = COLORS[c]
        out.append([round(x0 / 100.0, 4), round(y0 / 100.0, 4), round(z0 / 100.0, 4), round(x1 / 100.0, 4), round(y1 / 100.0, 4), round(z1 / 100.0, 4), r, g, b])
    return out


def cells(boxes, v=0.5):
    """Boxes in cm to a cell model of v cm cells for voxel_icons."""
    c = {}
    for x0, y0, z0, x1, y1, z1, col in boxes:
        for i in range(int(round(x0 / v)), int(round(x1 / v))):
            for j in range(int(round(y0 / v)), int(round(y1 / v))):
                for k in range(int(round(z0 / v)), int(round(z1 / v))):
                    c[(i, j, k)] = COLORS[col]
    return {"v": v / 100.0, "o": [0, 0, 0], "c": [[i, j, k, *col] for (i, j, k), col in c.items()]}


def main():
    pb, hb = pick_boxes(), head_boxes()
    if "--print" in sys.argv:
        print('\t"cast_pick_head": %s,' % json.dumps(hb).replace('"', '"'))
        print('\t"copper_pick": %s,' % json.dumps(pb))
    path = "assets/models/voxel_items.json"
    text = open(path).read()
    for key, boxes in [("copper_pick", lying(pb)), ("cast_pick_head", flat(hb))]:
        start = text.index('"%s":' % key)
        end = text.index("]]", start) + 2
        text = text[:start] + '"%s": %s' % (key, json.dumps(boxes)) + text[end:]
    open(path, "w").write(text)
    json.loads(text)
    icons = {"copper_pick": cells(pb), "cast_pick_head": cells(hb)}
    for key, d in icons.items():
        voxel_icons.render(d, size=64, ss=4, lay=False).save("assets/textures/items/%s.png" % key)
    sheets = [a for a in sys.argv[1:] if a.endswith(".png")]
    if sheets:
        sheet = Image.new("RGBA", (460, 260), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, key in enumerate(icons):
            sheet.alpha_composite(Image.open("assets/textures/items/%s.png" % key).convert("RGBA").resize((192, 192), Image.NEAREST), (20 + 220 * n, 10))
            dr.text((30 + 220 * n, 220), key, fill=(40, 34, 28, 255))
        sheet.save(sheets[0])


if __name__ == "__main__":
    main()
