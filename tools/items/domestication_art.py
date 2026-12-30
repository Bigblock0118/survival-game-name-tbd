"""Art generator for domesticated cereals: emmer wheat and domestic barley (Block, question 2215 (a)).

Pure Python stdlib (no Pillow required). Derives richer golden-amber emmer and
brighter pale-gold domestic barley assets from the existing wild einkorn and
wild barley icons, ground voxel boxes, entity sprites, and growing crop scenes:
- icons in assets/textures/items/{emmer,domestic_barley}_{ears,threshed,grain}.png
- ground boxes in assets/models/voxel_items_domestication.json
- crop sprites in assets/textures/entities/plant_{emmer,barley}*.png
- crop voxel scenes in assets/models/voxel_scenes_domestication.json
- optional preview sheet comparing wild vs domestic icons and ripe crop sprites

usage (from the repository root):
  python3 tools/items/domestication_art.py [PREVIEW_SHEET.png]
"""
import json
import os
import struct
import sys
import zlib

ITEM_TEX = "assets/textures/items"
ENT_TEX = "assets/textures/entities"
ITEM_SRC = "assets/models/voxel_items.json"
ITEM_OUT = "assets/models/voxel_items_domestication.json"
SCENE_SRC = "assets/models/voxel_scenes.json"
SCENE_OUT = "assets/models/voxel_scenes_domestication.json"


def _paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def read_png_rgba(path):
    raw = open(path, "rb").read()
    assert raw[:8] == b"\x89PNG\r\n\x1a\n"
    pos, w, h, ctype, idat = 8, 0, 0, 6, bytearray()
    while pos < len(raw):
        ln = struct.unpack(">I", raw[pos:pos + 4])[0]
        kind = raw[pos + 4:pos + 8]
        chunk = raw[pos + 8:pos + 8 + ln]
        pos += 12 + ln
        if kind == b"IHDR":
            w, h, bit, ctype = struct.unpack(">IIBB", chunk[:10])
            assert bit == 8 and ctype in (2, 6)
        elif kind == b"IDAT":
            idat.extend(chunk)
        elif kind == b"IEND":
            break
    bpp = 4 if ctype == 6 else 3
    stride = w * bpp
    data = zlib.decompress(bytes(idat))
    prev = bytearray(stride)
    pixels = []
    idx = 0
    for _ in range(h):
        flt = data[idx]
        idx += 1
        row = bytearray(data[idx:idx + stride])
        idx += stride
        for i in range(stride):
            a = row[i - bpp] if i >= bpp else 0
            b = prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            if flt == 1:
                row[i] = (row[i] + a) & 0xFF
            elif flt == 2:
                row[i] = (row[i] + b) & 0xFF
            elif flt == 3:
                row[i] = (row[i] + ((a + b) >> 1)) & 0xFF
            elif flt == 4:
                row[i] = (row[i] + _paeth(a, b, c)) & 0xFF
        for x in range(w):
            o = x * bpp
            pixels.append((row[o], row[o + 1], row[o + 2], row[o + 3] if bpp == 4 else 255))
        prev = row
    return w, h, pixels


def write_png_rgba(path, w, h, pixels):
    def chunk(tag, body):
        return struct.pack(">I", len(body)) + tag + body + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF)

    rows = bytearray()
    for y in range(h):
        rows.append(0)
        off = y * w
        for x in range(w):
            rows.extend(pixels[off + x])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def clamp_byte(v):
    return max(0, min(255, int(round(v))))


def tint_emmer(r, g, b):
    # Warmer, richer amber-gold than wild einkorn.
    if r > g + 8 and r > b + 20:
        return clamp_byte(r * 1.16 + 10), clamp_byte(g * 1.04), clamp_byte(b * 0.78)
    return clamp_byte(r * 1.06 + 4), clamp_byte(g * 1.06 + 2), clamp_byte(b * 0.88)


def tint_barley(r, g, b):
    # Brighter, fuller sunlit pale gold than wild barley.
    if r > b + 16:
        return clamp_byte(r * 1.14 + 10), clamp_byte(g * 1.12 + 8), clamp_byte(b * 0.9)
    return clamp_byte(r * 1.05 + 3), clamp_byte(g * 1.08 + 4), clamp_byte(b * 0.92)


def recolour_pixels(pixels, fn):
    out = []
    for r, g, b, a in pixels:
        if a == 0:
            out.append((r, g, b, 0))
        else:
            nr, ng, nb = fn(r, g, b)
            out.append((nr, ng, nb, a))
    return out


def recolour_boxes(boxes, fn):
    out = []
    for bx in boxes:
        nr, ng, nb = fn(bx[6], bx[7], bx[8])
        out.append([bx[0], bx[1], bx[2], bx[3], bx[4], bx[5], nr, ng, nb])
    return out


def recolour_scene(scene, fn):
    out = {
        "v": scene.get("v", 0.025),
        "parts": {},
    }
    if "standard" in scene:
        out["standard"] = scene["standard"]
    if "points" in scene:
        out["points"] = scene["points"]
    for pname, pdata in scene.get("parts", {}).items():
        cells = []
        for c in pdata.get("c", []):
            nr, ng, nb = fn(c[3], c[4], c[5])
            cells.append([c[0], c[1], c[2], nr, ng, nb])
        npd = {"c": cells}
        if "tag" in pdata:
            npd["tag"] = pdata["tag"]
        out["parts"][pname] = npd
    return out


def draw_preview_sheet(sheet_path, tiles):
    # tiles: list of rows, each row is list of (w, h, pixels)
    cell_w, cell_h, scale, pad = 64, 64, 2, 12
    cols = max(len(r) for r in tiles)
    rows = len(tiles)
    sw = cols * (cell_w * scale + pad) + pad
    sh = rows * (cell_h * scale + pad) + pad
    bg = (44, 38, 34, 255)
    canvas = [bg] * (sw * sh)
    for ry, row in enumerate(tiles):
        for cx, (w, h, px) in enumerate(row):
            ox = pad + cx * (cell_w * scale + pad) + ((cell_w - w) * scale) // 2
            oy = pad + ry * (cell_h * scale + pad) + ((cell_h - h) * scale) // 2
            for y in range(h):
                for x in range(w):
                    sr, sg, sb, sa = px[y * w + x]
                    if sa == 0:
                        continue
                    c = (
                        (sr * sa + bg[0] * (255 - sa)) // 255,
                        (sg * sa + bg[1] * (255 - sa)) // 255,
                        (sb * sa + bg[2] * (255 - sa)) // 255,
                        255,
                    )
                    for dy in range(scale):
                        for dx in range(scale):
                            tx = ox + x * scale + dx
                            ty = oy + y * scale + dy
                            if 0 <= tx < sw and 0 <= ty < sh:
                                canvas[ty * sw + tx] = c
    write_png_rgba(sheet_path, sw, sh, canvas)


def main():
    sheet_path = sys.argv[1] if len(sys.argv) > 1 else None
    item_pairs = [
        ("einkorn_ears", "emmer_ears", tint_emmer),
        ("einkorn_threshed", "emmer_threshed", tint_emmer),
        ("einkorn_grain", "emmer_grain", tint_emmer),
        ("barley_ears", "domestic_barley_ears", tint_barley),
        ("barley_threshed", "domestic_barley_threshed", tint_barley),
        ("barley_grain", "domestic_barley_grain", tint_barley),
    ]
    ent_pairs = [
        ("plant_wild_einkorn", "plant_emmer", tint_emmer),
        ("plant_wild_einkorn_young_1", "plant_emmer_young_1", tint_emmer),
        ("plant_wild_einkorn_young_2", "plant_emmer_young_2", tint_emmer),
        ("plant_wild_einkorn_mature_1", "plant_emmer_mature_1", tint_emmer),
        ("plant_wild_einkorn_mature_2", "plant_emmer_mature_2", tint_emmer),
        ("plant_wild_einkorn_ripe_1", "plant_emmer_ripe_1", tint_emmer),
        ("plant_wild_einkorn_ripe_2", "plant_emmer_ripe_2", tint_emmer),
        ("plant_wild_barley", "plant_barley", tint_barley),
        ("plant_wild_barley_young_1", "plant_barley_young_1", tint_barley),
        ("plant_wild_barley_young_2", "plant_barley_young_2", tint_barley),
        ("plant_wild_barley_mature_1", "plant_barley_mature_1", tint_barley),
        ("plant_wild_barley_mature_2", "plant_barley_mature_2", tint_barley),
        ("plant_wild_barley_ripe_1", "plant_barley_ripe_1", tint_barley),
        ("plant_wild_barley_ripe_2", "plant_barley_ripe_2", tint_barley),
    ]

    preview_items = {}
    for src, dst, fn in item_pairs:
        w, h, px = read_png_rgba(os.path.join(ITEM_TEX, src + ".png"))
        npx = recolour_pixels(px, fn)
        write_png_rgba(os.path.join(ITEM_TEX, dst + ".png"), w, h, npx)
        preview_items[src] = (w, h, px)
        preview_items[dst] = (w, h, npx)

    preview_ents = {}
    for src, dst, fn in ent_pairs:
        w, h, px = read_png_rgba(os.path.join(ENT_TEX, src + ".png"))
        npx = recolour_pixels(px, fn)
        write_png_rgba(os.path.join(ENT_TEX, dst + ".png"), w, h, npx)
        preview_ents[src] = (w, h, px)
        preview_ents[dst] = (w, h, npx)

    src_boxes = json.load(open(ITEM_SRC, "r", encoding="utf-8"))
    out_boxes = {
        "_about": "Ground models for emmer wheat and domestic barley items, recoloured from einkorn/barley boxes by tools/items/domestication_art.py. Merged over voxel_items.json by VoxelItems.",
    }
    for src, dst, fn in sorted(item_pairs, key=lambda x: x[1]):
        out_boxes[dst] = recolour_boxes(src_boxes[src], fn)
    with open(ITEM_OUT, "w", encoding="utf-8") as f:
        json.dump(out_boxes, f, indent=None, separators=(",", ":"))

    src_scenes = json.load(open(SCENE_SRC, "r", encoding="utf-8"))
    out_scenes = {
        "_about": "Growing crop voxel scenes for emmer wheat and domestic barley, recoloured from wild einkorn/barley scenes by tools/items/domestication_art.py. Merged over voxel_scenes.json by VoxelItems.",
    }
    for sp_src, sp_dst, fn in [("wild_einkorn", "emmer", tint_emmer), ("wild_barley", "barley", tint_barley)]:
        for st in ["young", "mature", "ripe"]:
            for v in ["1", "2"]:
                sk = f"plant.{sp_src}_{st}_{v}"
                dk = f"plant.{sp_dst}_{st}_{v}"
                out_scenes[dk] = recolour_scene(src_scenes[sk], fn)
    with open(SCENE_OUT, "w", encoding="utf-8") as f:
        json.dump(out_scenes, f, indent=None, separators=(",", ":"))

    if sheet_path:
        rows = [
            [
                preview_items["einkorn_ears"], preview_items["emmer_ears"],
                preview_items["einkorn_threshed"], preview_items["emmer_threshed"],
                preview_items["einkorn_grain"], preview_items["emmer_grain"],
            ],
            [
                preview_items["barley_ears"], preview_items["domestic_barley_ears"],
                preview_items["barley_threshed"], preview_items["domestic_barley_threshed"],
                preview_items["barley_grain"], preview_items["domestic_barley_grain"],
            ],
            [
                preview_ents["plant_wild_einkorn_ripe_1"], preview_ents["plant_emmer_ripe_1"],
                preview_ents["plant_wild_barley_ripe_1"], preview_ents["plant_barley_ripe_1"],
                preview_ents["plant_wild_einkorn_mature_1"], preview_ents["plant_emmer_mature_1"],
            ],
        ]
        draw_preview_sheet(sheet_path, rows)

    print("wrote domestication icons, sprites, ground boxes, and crop voxel scenes")


if __name__ == "__main__":
    main()
