"""Voxel art for the hammerstone, clearly shaped from the cobble it is struck from
(Block, 2026-12-25: "hammerstones should be clearly refined frome the stone shape").

The bank cobble is a smooth, round egg; the hammerstone is pecked into a squat loaf
with straight sides and two flat striking faces at its ends, pale and pitted from
blows, a lighter band where the pecking stops, and a shallow grip dimple on each
side. About 13 by 9 by 8 cm. Cells in the voxelized.json format ({"v", "o", "c":
[[i, j, k, r, g, b]], "lie", "src"}).

It replaces the "hammerstone" entry of assets/models/voxelized.json (one line,
written back with the same separators, so the other entries stay byte for byte),
and the 64 px icon named for it in data/textures.json is rendered from the same
cells.

usage (from the repository root):
  python3 -I tools/items/hammerstone_art.py [PREVIEW.png]
"""
import json
import os
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "tools", "items"))
import voxel_icons   # noqa: E402

OUT = "assets/models/voxelized.json"
V = 0.012
NX, NY, NZ = 11, 7, 7          # along the stone, across, up
BODY = [(150, 148, 143), (144, 142, 138), (156, 154, 149)]
BAND = (174, 172, 166)         # where the pecking stops short of the ends
FACE = (200, 197, 190)         # the battered striking faces
PIT = (118, 116, 112)          # pits and crushing in the faces


def cells():
    out = {}
    cy, cz = (NY - 1) / 2.0, (NZ - 1) / 2.0
    for i in range(NX):
        for j in range(NY):
            for k in range(NZ):
                # an oval cross-section, its corners rounded off; the ends slightly narrower
                end = i in (0, NX - 1)
                ry, rz = (NY / 2.0 - (0.6 if end else 0.0)), (NZ / 2.0 - (0.6 if end else 0.0))
                dy, dz = (j - cy) / ry, (k - cz) / rz
                if dy * dy + dz * dz > 1.0:
                    continue
                # a shallow grip dimple in the middle of each side
                if abs(j - cy) >= cy - 0.1 and 4 <= i <= 6 and abs(k - cz) <= 1:
                    continue
                h = ((i * 73856093) ^ (j * 19349663) ^ (k * 83492791) ^ 2025) & 0xffff
                if end:
                    col = PIT if h % 3 == 0 else FACE
                elif i in (1, NX - 2):
                    col = BAND
                else:
                    col = BODY[h % len(BODY)]
                out[(i, j, k)] = col
    return out


def entry(c):
    cs = sorted([[i, j, k, *c[(i, j, k)]] for (i, j, k) in c])
    return {"v": V, "o": [round(-NX * V / 2.0, 4), round(-NY * V / 2.0, 4), round(-NZ * V / 2.0, 4)], "c": cs,
            "lie": round(NZ * V / 2.0, 4), "src": "tools/items/hammerstone_art.py"}


def main():
    raw = open(OUT).read()
    data = json.loads(raw)
    d = entry(cells())
    data["hammerstone"] = d
    open(OUT, "w").write(json.dumps(data, separators=(",", ":")) + ("\n" if raw.endswith("\n") else ""))
    icon = "assets/textures/items/%s.png" % json.load(open("data/textures.json"))["items"]["hammerstone"]
    voxel_icons.render(d).save(icon)
    print("hammerstone:", len(d["c"]), "cells; icon", icon)
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw
        cob = json.loads(open("assets/models/voxel_items_extra.json").read())["granite_cobble"]
        sheet = Image.new("RGBA", (560, 300), (226, 220, 206, 255))
        sheet.alpha_composite(voxel_icons.render(cob, size=256, ss=2), (16, 8))
        sheet.alpha_composite(voxel_icons.render(d, size=256, ss=2), (288, 8))
        dr = ImageDraw.Draw(sheet)
        dr.text((90, 272), "Granite cobble (found)", fill=(40, 34, 28, 255))
        dr.text((340, 272), "Hammerstone (struck from it)", fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
