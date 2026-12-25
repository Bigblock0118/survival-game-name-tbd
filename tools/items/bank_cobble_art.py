"""Voxel art for the granite and limestone bank cobbles (Block, 2026-12-25: hammerstones
are struck from a hard stone on rock instead of lying ready on the banks, and the
cobbles are knapping stones, the same item as the other stones).

A river-worn cobble lying on the ground: a smooth, slightly flattened egg. Granite is
mottled grey with dark and light grains, darker and plainer than the hammerstone struck
from it, which keeps its pale battered end; limestone is pale cream and smoother. Cells in the voxelized.json format
({"v", "o", "c": [[i, j, k, r, g, b]], "lie", "src"}), written as one line of
assets/models/voxel_items_extra.json (VoxelItems merges it); the 64 px inventory icon
is rendered from the same cells by tools/items/voxel_icons.py's renderer.

usage (from the repository root):
  python3 -I tools/items/bank_cobble_art.py [PREVIEW.png]
Run `godot --headless --path . --import` afterwards for a new icon.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "tools", "items"))
import voxel_icons   # noqa: E402

OUT = "assets/models/voxel_items_extra.json"
ICONS = "assets/textures/items/%s.png"
V = 0.012
# tones, a dark grain and a light grain for each stone, and how often each grain shows
STONES = {
    "granite_cobble": ([(134, 133, 130), (128, 127, 125), (140, 139, 135)], (88, 88, 92), (176, 174, 168), 29, 31),
    "limestone_cobble": ([(196, 188, 168), (188, 180, 160), (204, 197, 178)], (170, 160, 138), (220, 214, 198), 71, 73),
}


def cells(look):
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
                tones, dark, light, dn, ln = STONES[look]
                col = tones[(h >> 3) % len(tones)]
                if g % dn == 0:
                    col = dark
                elif g % ln == 0:
                    col = light
                out[(a, b, k)] = col
    return out


def entry(c):
    ks = list(c)
    lo = [min(k[q] for k in ks) for q in range(3)]
    hi_z = (max(k[2] for k in ks) + 1 - lo[2]) * V
    cs = [[k[0] - lo[0], k[1] - lo[1], k[2] - lo[2], *c[k]] for k in sorted(ks)]
    return {"v": V, "o": [round(lo[0] * V, 4), round(lo[1] * V, 4), round(lo[2] * V, 4)], "c": cs,
            "lie": round(hi_z / 2.0, 4), "src": "tools/items/bank_cobble_art.py"}


def write_line(key, d):
    """Put key's entry on its own line of OUT, replacing an older one, keeping every other line."""
    lines = open(OUT).read().rstrip().split("\n")
    body = [l for l in lines[1:-1] if not l.strip().startswith('"%s":' % key)]
    body = [l.rstrip().rstrip(",") for l in body]
    body.append('  "%s": %s' % (key, json.dumps(d, separators=(",", ":"))))
    head = [body[0]] + sorted(body[1:], key=lambda l: l.strip())   # _about first, then by key
    open(OUT, "w").write("{\n" + ",\n".join(head) + "\n}\n")


def main():
    made = {}
    for look in STONES:
        d = entry(cells(look))
        write_line(look, d)
        voxel_icons.render(d).save(ICONS % look)
        made[look] = d
        print(look + ":", len(d["c"]), "cells; icon", ICONS % look)
    lines = [l for l in open(OUT).read().split("\n") if not l.strip().startswith('"round_stone":')]
    open(OUT, "w").write("\n".join(lines).replace(",\n}", "\n}"))   # the old round stone's line
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw
        ham = json.load(open("assets/models/voxelized.json"))["hammerstone"]
        pics = [(made["granite_cobble"], "Granite cobble"), (made["limestone_cobble"], "Limestone cobble"), (ham, "Hammerstone (struck)")]
        sheet = Image.new("RGBA", (16 + 272 * len(pics), 300), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, (d, label) in enumerate(pics):
            sheet.alpha_composite(voxel_icons.render(d, size=256, ss=2), (16 + 272 * n, 8))
            dr.text((70 + 272 * n, 272), label, fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
