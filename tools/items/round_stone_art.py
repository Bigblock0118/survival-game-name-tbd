"""Voxel art for the round stone (Block, 2026-12-25: hammerstones are struck from a
hard stone on rock instead of lying ready on the banks).

A river-worn cobble lying on the ground: a smooth, slightly flattened egg of mottled
grey stone with a few dark and light grains, darker and plainer than the hammerstone
struck from it, which keeps its pale battered end. Cells in the voxelized.json format
({"v", "o", "c": [[i, j, k, r, g, b]], "lie", "src"}), written as one line of
assets/models/voxel_items_extra.json (VoxelItems merges it); the 64 px inventory icon
is rendered from the same cells by tools/items/voxel_icons.py's renderer.

usage (from the repository root):
  python3 -I tools/items/round_stone_art.py [PREVIEW.png]
Run `godot --headless --path . --import` afterwards for a new icon.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "tools", "items"))
import voxel_icons   # noqa: E402

OUT = "assets/models/voxel_items_extra.json"
ICON = "assets/textures/items/round_stone.png"
V = 0.012
GREY = [(134, 133, 130), (128, 127, 125), (140, 139, 135)]
DARK = (96, 96, 100)
LIGHT = (172, 170, 164)


def cells():
    """A flattened egg about 15 by 11 by 12 cm, its top a little paler where it dried."""
    rx, ry, rz = 0.072, 0.05, 0.058
    out = {}
    n = int(math.ceil(max(rx, ry, rz) / V)) + 1
    for a in range(-n, n):
        for b in range(0, 2 * n):
            for k in range(-n, n):
                x, y, z = (a + 0.5) * V, (b + 0.5) * V - ry, (k + 0.5) * V
                # a touch egg-shaped: fuller at +x
                sx = rx * (1.06 if x > 0 else 0.94)
                if (x / sx) ** 2 + (y / ry) ** 2 + (z / rz) ** 2 > 1.0:
                    continue
                # tones in patches of 3 cells, so the stone reads smooth, with a few grains
                h = (((a // 3) * 73856093) ^ ((b // 3) * 19349663) ^ ((k // 3) * 83492791) ^ 2025122) & 0xffff
                g = ((a * 73856093) ^ (b * 19349663) ^ (k * 83492791)) & 0xffff
                col = GREY[(h >> 3) % len(GREY)]
                if g % 61 == 0:
                    col = DARK
                elif g % 67 == 0:
                    col = LIGHT
                out[(a, b, k)] = col
    return out


def entry(c):
    ks = list(c)
    lo = [min(k[q] for k in ks) for q in range(3)]
    hi_z = (max(k[2] for k in ks) + 1 - lo[2]) * V
    cs = [[k[0] - lo[0], k[1] - lo[1], k[2] - lo[2], *c[k]] for k in sorted(ks)]
    return {"v": V, "o": [round(lo[0] * V, 4), round(lo[1] * V, 4), round(lo[2] * V, 4)], "c": cs,
            "lie": round(hi_z / 2.0, 4), "src": "tools/items/round_stone_art.py"}


def write_line(key, d):
    """Put key's entry on its own line of OUT, replacing an older one, keeping every other line."""
    lines = open(OUT).read().rstrip().split("\n")
    body = [l for l in lines[1:-1] if not l.strip().startswith('"%s":' % key)]
    body = [l.rstrip().rstrip(",") for l in body]
    body.append('  "%s": %s' % (key, json.dumps(d, separators=(",", ":"))))
    head = [body[0]] + sorted(body[1:], key=lambda l: l.strip())   # _about first, then by key
    open(OUT, "w").write("{\n" + ",\n".join(head) + "\n}\n")


def main():
    d = entry(cells())
    write_line("round_stone", d)
    voxel_icons.render(d).save(ICON)
    print("round_stone:", len(d["c"]), "cells; icon", ICON)
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw
        ham = json.load(open("assets/models/voxelized.json"))["hammerstone"]
        a = voxel_icons.render(d, size=256, ss=2)
        b = voxel_icons.render(ham, size=256, ss=2)
        sheet = Image.new("RGBA", (560, 300), (226, 220, 206, 255))
        sheet.alpha_composite(a, (16, 8))
        sheet.alpha_composite(b, (288, 8))
        dr = ImageDraw.Draw(sheet)
        dr.text((70, 272), "Round stone (on the banks)", fill=(40, 34, 28, 255))
        dr.text((340, 272), "Hammerstone (struck from it)", fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
