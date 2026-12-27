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
    # Marker stones (Block, 2026-12-27): the soft rocks that lie under much of the ground. Sandstone is warm tan and
    # grainy, shale a dark blue-grey that splits in flat plates.
    "sandstone_cobble": ([(190, 160, 118), (182, 152, 110), (198, 170, 126)], (150, 122, 86), (216, 194, 150), 33, 47),
    "shale_cobble": ([(92, 94, 102), (86, 88, 96), (100, 102, 110)], (58, 60, 68), (132, 134, 142), 37, 53),
    "slate_cobble": ([(80, 86, 98), (74, 80, 92), (88, 94, 106)], (50, 56, 68), (122, 130, 146), 41, 59),
    # Chalk (Block, 2026-12-27, question 98601): soft, bright and chalky white, with a few grey flecks.
    "chalk_cobble": ([(232, 230, 222), (224, 222, 214), (238, 236, 230)], (196, 194, 186), (248, 247, 242), 43, 61),
}


# The smooth egg shape lying on the ground beside the ridged lump (Block, 2026-12-26: "ridged
# lumps and egg shapes can spawn still being the same item"): tones, a dark and a light grain
# and how often each shows, for the four cobble rocks.
EGGS = {
    "granite_cobble": ([(134, 133, 130), (128, 127, 125), (140, 139, 135)], (88, 88, 92), (176, 174, 168), 29, 31),
    "limestone_cobble": ([(196, 188, 168), (188, 180, 160), (204, 197, 178)], (170, 160, 138), (220, 214, 198), 71, 73),
    "quartzite_cobble": ([(196, 176, 158), (184, 162, 144), (206, 188, 170)], (150, 130, 114), (222, 208, 194), 37, 41),
    "basalt_cobble": ([(108, 100, 92), (96, 90, 84), (116, 108, 98)], (60, 58, 60), (128, 122, 116), 31, 43),
    "sandstone_cobble": ([(190, 160, 118), (182, 152, 110), (198, 170, 126)], (150, 122, 86), (216, 194, 150), 33, 47),
    "shale_cobble": ([(92, 94, 102), (86, 88, 96), (100, 102, 110)], (58, 60, 68), (132, 134, 142), 37, 53),
    "slate_cobble": ([(80, 86, 98), (74, 80, 92), (88, 94, 106)], (50, 56, 68), (122, 130, 146), 41, 59),
    # Chalk (Block, 2026-12-27, question 98601): soft, bright and chalky white, with a few grey flecks.
    "chalk_cobble": ([(232, 230, 222), (224, 222, 214), (238, 236, 230)], (196, 194, 186), (248, 247, 242), 43, 61),
}


def egg_cells(look):
    """A flattened egg about 15 by 11 by 12 cm, its top a little paler where it dried."""
    rx, ry, rz = 0.072, 0.05, 0.058
    out = {}
    n = int(math.ceil(max(rx, ry, rz) / V)) + 1
    tones, dark, light, dn, ln = EGGS[look]
    for a in range(-n, n):
        for b in range(0, 2 * n):
            for k in range(-n, n):
                x, y, z = (a + 0.5) * V, (b + 0.5) * V - ry, (k + 0.5) * V
                sx = rx * (1.06 if x > 0 else 0.94)   # a touch egg-shaped: fuller at +x
                if (x / sx) ** 2 + (y / ry) ** 2 + (z / rz) ** 2 > 1.0:
                    continue
                # tones in patches of 3 cells, so the stone reads smooth, with a few grains
                h = (((a // 3) * 73856093) ^ ((b // 3) * 19349663) ^ ((k // 3) * 83492791) ^ 2025122) & 0xffff
                g = ((a * 73856093) ^ (b * 19349663) ^ (k * 83492791)) & 0xffff
                col = tones[(h >> 3) % len(tones)]
                if g % dn == 0:
                    col = dark
                elif g % ln == 0:
                    col = light
                out[(a, b, k)] = col
    return out


def _shape_cells(look, inside, rx, ry, rz):
    """Cells of a cobble whose shape is `inside(x, y, z)` (metres from its middle, y up from its middle),
    in the egg's tones and grains, lying on the ground (the bottom row at y 0)."""
    out = {}
    n = int(math.ceil(max(rx, ry, rz) / V)) + 1
    tones, dark, light, dn, ln = EGGS[look]
    for a in range(-n, n):
        for b in range(0, 2 * n):
            for k in range(-n, n):
                x, y, z = (a + 0.5) * V, (b + 0.5) * V - ry, (k + 0.5) * V
                rough = (((a * 2246822519) ^ (b * 3266489917) ^ (k * 668265263)) & 0xffff) / 65536.0
                if not inside(x, y, z, rough):
                    continue
                h = (((a // 3) * 73856093) ^ ((b // 3) * 19349663) ^ ((k // 3) * 83492791) ^ 2025122) & 0xffff
                g = ((a * 73856093) ^ (b * 19349663) ^ (k * 83492791)) & 0xffff
                col = tones[(h >> 3) % len(tones)]
                if g % dn == 0:
                    col = dark
                elif g % ln == 0:
                    col = light
                out[(a, b, k)] = col
    return out


def flat_cells(look):
    """A flat, slab-like cobble about 18 by 5 by 14 cm with a squarish, slightly ragged outline (Block, 2026-12-27:
    every cobble has 3 or 4 looks, the same item)."""
    rx, ry, rz = 0.09, 0.07, 0.024   # z is the height once the model is laid down on the ground (EntityViews turns y to the ground plane)

    def inside(x, y, z, rough):
        return (abs(x) / rx) ** 2.6 + (abs(y) / ry) ** 2 + (abs(z) / rz) ** 2.6 <= 0.9 + 0.2 * rough
    return _shape_cells(look, inside, rx, ry, rz)


def angular_cells(look):
    """A chunky, angular cobble about 14 by 11 by 12 cm: a rounded block with one corner knocked off."""
    rx, ry, rz = 0.07, 0.06, 0.055

    def inside(x, y, z, rough):
        if (abs(x) / rx) ** 4 + (abs(y) / ry) ** 4 + (abs(z) / rz) ** 4 > 1.0 + 0.15 * (rough - 0.5):
            return False
        return x / rx + 0.8 * z / rz + 0.5 * y / ry < 1.25   # the broken corner
    return _shape_cells(look, inside, rx, ry, rz)


def cells(look, table=None):
    """The quartzite cobble's cells (the same shape as the basalt cobble's), recoloured by rock.

    Block's playtest, 2026-12-26: a granite cobble's model was not the same as the other
    knapping stones'. Each tone of the quartzite model is scaled towards the stone's own tone,
    and a few dark and light grains are added the way the first egg-shaped draft had them.
    """
    boxes = json.load(open("assets/models/voxel_items.json"))["quartzite_cobble"]
    lo = [min(b[q] for b in boxes) for q in range(3)]
    base = tuple(sum(b[6 + q] * (b[3] - b[0]) for b in boxes) / sum(b[3] - b[0] for b in boxes) for q in range(3))
    tones, dark, light, dn, ln = (table or STONES)[look]
    want = tuple(sum(t[q] for t in tones) / len(tones) for q in range(3))
    out = {}
    for b in boxes:
        ni = int(round((b[3] - b[0]) / V))
        for n in range(ni):
            a = int(round((b[0] - lo[0]) / V)) + n
            y = int(round((b[1] - lo[1]) / V))
            k = int(round((b[2] - lo[2]) / V))
            col = tuple(min(255, int(round(b[6 + q] * want[q] / base[q]))) for q in range(3))
            g = ((a * 73856093) ^ (y * 19349663) ^ (k * 83492791)) & 0xffff
            if g % dn == 0:
                col = dark
            elif g % ln == 0:
                col = light
            out[(a, y, k)] = col
    return out


def recolour_icon(look):
    """The quartzite cobble's icon with each pixel scaled towards the stone's own tone."""
    import numpy as np
    from PIL import Image
    im = np.array(Image.open(ICONS % "quartzite_cobble").convert("RGBA")).astype(float)
    solid = im[..., 3] > 200
    base = im[solid][:, :3].mean(axis=0)
    tones = STONES[look][0]
    want = np.array([sum(t[q] for t in tones) / len(tones) for q in range(3)])
    im[..., :3] = np.clip(im[..., :3] * want / base, 0, 255)
    return Image.fromarray(im.astype("uint8"), "RGBA")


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
        recolour_icon(look).save(ICONS % look)
        made[look] = d
        print(look + ":", len(d["c"]), "cells; icon", ICONS % look)
    for look in EGGS:   # the other shapes, drawn on the ground by item id (GroundLook.variant)
        write_line(look + "_egg", entry(egg_cells(look)))
        write_line(look + "_flat", entry(flat_cells(look)))
        write_line(look + "_angular", entry(angular_cells(look)))
    lines = [l for l in open(OUT).read().split("\n") if not l.strip().startswith('"round_stone":')]
    open(OUT, "w").write("\n".join(lines).replace(",\n}", "\n}"))   # the old round stone's line
    if len(sys.argv) > 2:   # a sheet of every cobble in each of its four looks
        from PIL import Image, ImageDraw
        rocks = list(EGGS)
        sheet = Image.new("RGBA", (16 + 176 * 4, 40 + 150 * len(rocks)), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for r, look in enumerate(rocks):
            looks = [("ridged", made[look] if look in made else None), ("egg", entry(egg_cells(look))),
                     ("flat", entry(flat_cells(look))), ("angular", entry(angular_cells(look)))]
            dr.text((8, 40 + 150 * r + 70), look.replace("_", " "), fill=(40, 34, 28, 255))
            for c, (label, d) in enumerate(looks):
                if d is None:   # the quartzite and basalt cobbles' ridged models are in the main file: shown re-made in their own tones
                    d = entry(cells(look, EGGS))
                sheet.alpha_composite(voxel_icons.render(d, size=140, ss=2, span_m=0.27), (96 + 168 * c, 30 + 150 * r))   # one scale for all, so flat reads flat
                if r == 0:
                    dr.text((130 + 168 * c, 8), label, fill=(40, 34, 28, 255))
        sheet.save(sys.argv[2])
        print("sheet", sys.argv[2])
    if len(sys.argv) > 1:
        from PIL import Image, ImageDraw
        ham = json.load(open("assets/models/voxelized.json"))["hammerstone"]
        pics = [(made["granite_cobble"], "Granite cobble"), (made["limestone_cobble"], "Limestone cobble"),
                (made["sandstone_cobble"], "Sandstone cobble"), (made["shale_cobble"], "Shale cobble"), (ham, "Hammerstone (struck)")]
        sheet = Image.new("RGBA", (16 + 272 * len(pics), 300), (226, 220, 206, 255))
        dr = ImageDraw.Draw(sheet)
        for n, (d, label) in enumerate(pics):
            sheet.alpha_composite(voxel_icons.render(d, size=256, ss=2), (16 + 272 * n, 8))
            dr.text((70 + 272 * n, 272), label, fill=(40, 34, 28, 255))
        sheet.save(sys.argv[1])
        print("preview", sys.argv[1])


if __name__ == "__main__":
    main()
