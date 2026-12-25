"""Voxel art for the sharp flake as a blade (Block, 2026-12-25: "flakes should have a
more blade shape").

A long, narrow, parallel-sided blade struck from a core: flat underneath, a ridge
running down its back between two facets, thin straight edges, a small bulb at the
struck end and a pointed tip, bowed a little along its length. About 10.8 by 3.6 by
1.2 cm. Cells in the voxelized.json format ({"v", "o", "c": [[i, j, k, r, g, b]],
"lie", "src"}): x across, y along the blade, z up from the flat face. The chert
colours are recoloured for other stones by StoneLooks, by brightness, so a flint or
obsidian flake keeps the same light and shade.

It replaces the "chert_flake" entry of assets/models/voxelized.json (one line, written
back with the same separators, so the other entries stay byte for byte), and the 64 px
icon assets/textures/items/chert_flake.png is rendered from the same cells.

usage (from the repository root):
  python3 -I tools/items/flake_blade_art.py [PREVIEW.png]
"""
import json
import math
import subprocess
import os
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "tools", "items"))
import voxel_icons   # noqa: E402

OUT = "assets/models/voxelized.json"
ICON = "assets/textures/items/chert_flake.png"
V = 0.006
LENGTH = 18
EDGE = (206, 180, 168)      # thin edges, catching the light
FACET = [(176, 149, 138), (166, 140, 130)]
RIDGE = (140, 119, 110)
BULB = (128, 108, 100)
FLAT = (184, 156, 145)


def width_at(j):
    """Half width in cells along the blade: a narrow butt, parallel sides, a pointed tip."""
    t = j / (LENGTH - 1)
    if t < 0.12:
        return 2.0 + t / 0.12 * 1.0
    if t > 0.78:
        return 3.0 * max(0.25, (1.0 - t) / 0.22)
    return 3.0


def cells():
    out = {}
    for j in range(LENGTH):
        t = j / (LENGTH - 1)
        bow = 0.9 * math.sin(math.pi * t)            # bowed a little along its length
        cx = 3.0 + bow
        hw = width_at(j)
        lo, hi = int(math.floor(cx - hw + 0.5)), int(math.floor(cx + hw - 0.5))
        for i in range(lo, hi + 1):
            edge = i == lo or i == hi
            out[(i, j, 0)] = EDGE if edge else FACET[(i + j // 3) % 2]
        # two ridges down the back where earlier blades came off, a flat facet
        # between them; the bulb at the struck end
        if 1 <= j <= LENGTH - 4 and hi - lo >= 4:
            ri = int(round(cx))
            out[(ri - 1, j, 1)] = RIDGE
            out[(ri + 1, j, 1)] = RIDGE
            out[(ri, j, 0)] = FLAT
            if j <= 2:
                out[(ri, j, 1)] = BULB
        elif 1 <= j <= LENGTH - 3 and hi - lo >= 2:
            out[(int(round(cx)), j, 1)] = RIDGE
    return out


def entry(c):
    ks = list(c)
    lo = [min(k[q] for k in ks) for q in range(3)]
    hi = [max(k[q] for k in ks) + 1 for q in range(3)]
    # the pack models' z runs down from the top face, so the back is stored at z 0
    cs = sorted([[k[0] - lo[0], k[1] - lo[1], hi[2] - 1 - k[2], *c[k]] for k in ks])
    o = [round(-(hi[0] - lo[0]) * V / 2.0, 4), round(-(hi[1] - lo[1]) * V / 2.0, 4), round(-(hi[2] - lo[2]) * V / 2.0, 4)]
    return {"v": V, "o": o, "c": cs, "lie": round((hi[2] - lo[2]) * V / 2.0, 4), "src": "tools/items/flake_blade_art.py"}


def main():
    raw = open(OUT).read()
    data = json.loads(raw)
    old = data["chert_flake"]
    d = entry(cells())
    data["chert_flake"] = d
    text = json.dumps(data, separators=(",", ":"))
    open(OUT, "w").write(text + ("\n" if raw.endswith("\n") else ""))
    voxel_icons.render(d).save(ICON)
    print("chert_flake:", len(d["c"]), "cells; icon", ICON)
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw
        sheet = Image.new("RGBA", (560, 300), (226, 220, 206, 255))
        old = json.loads(subprocess.run(["git", "show", "origin/main:" + OUT], capture_output=True, text=True).stdout or raw)["chert_flake"]
        sheet.alpha_composite(voxel_icons.render(old, size=256, ss=2), (16, 8))
        sheet.alpha_composite(voxel_icons.render(d, size=256, ss=2), (288, 8))
        dr = ImageDraw.Draw(sheet)
        dr.text((90, 272), "Sharp flake (before)", fill=(40, 34, 28, 255))
        dr.text((350, 272), "Sharp flake, a blade (now)", fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
