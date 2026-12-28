"""Chunky voxel art for crab apple jam and cherry jam (Block, question 4101 (a)).

Recolours only the jam pixels of `berry_jam.png` / `elderberry_jam.png` so the
clay jar and tied cloth cover match the existing jam icons, exports matching
ground models to `assets/models/voxel_items_fruit_preserves.json`, and optionally writes a
side-by-side preview sheet (pure Python stdlib, no Pillow required).

usage (from the repository root):
  python3 tools/items/fruit_preserves_art.py [SHEET.png]
"""
import json
import os
import struct
import sys
import zlib

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_fruit_preserves.json"

CLAY = [(176, 124, 84), (158, 108, 72), (192, 140, 96)]
CLOTH = [(226, 214, 186), (210, 198, 170)]
STRING = (122, 90, 56)

# Jam palettes: base, shadow/drip, highlight
CRAB_APPLE = [(194, 142, 46), (164, 114, 34), (218, 170, 68)]
CHERRY = [(118, 18, 34), (92, 14, 26), (146, 30, 48)]


def _paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def read_png_rgba(path):
    """Read an 8-bit RGB or RGBA PNG into (w, h, list_of_rgba_tuples)."""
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
    """Write an 8-bit RGBA PNG."""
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


def jar(jam):
    """Same geometry as tools/items/jam_art.py."""
    b = []
    b.append([-3.4, 0.0, -3.4, 3.4, 0.8, 3.4, CLAY[1]])
    for (x0, z0, x1, z1) in [(-3.8, -3.8, 3.8, -2.6), (-3.8, 2.6, 3.8, 3.8), (-3.8, -2.6, -2.6, 2.6), (2.6, -2.6, 3.8, 2.6)]:
        b.append([x0, 0.8, z0, x1, 4.4, z1, CLAY[0]])
    b.append([-3.8, 4.4, -3.8, 3.8, 5.0, -3.0, CLAY[2]])
    b.append([-3.8, 4.4, 3.0, 3.8, 5.0, 3.8, CLAY[2]])
    b.append([-3.8, 4.4, -3.0, -3.0, 5.0, 3.0, CLAY[2]])
    b.append([3.0, 4.4, -3.0, 3.8, 5.0, 3.0, CLAY[2]])
    b.append([-2.6, 0.8, -2.6, 2.6, 4.8, 2.6, jam[0]])
    b.append([-2.2, 4.8, -2.2, 2.2, 5.4, 2.2, jam[2]])
    b.append([-1.2, 5.4, -1.2, 1.2, 5.8, 1.2, jam[2]])
    b.append([-1.8, 4.9, 3.8, 0.6, 5.3, 4.1, jam[1]])
    b.append([5.0, 0.0, -2.2, 9.6, 0.5, 2.4, CLOTH[0]])
    b.append([5.6, 0.5, -1.6, 9.0, 0.9, 1.8, CLOTH[1]])
    b.append([6.6, 0.9, -0.4, 8.0, 1.3, 0.8, STRING])
    return b


def finish(boxes, scale=0.01):
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx = (lo[0] + hi[0]) / 2
    cz = (lo[2] + hi[2]) / 2
    out = []
    for b in boxes:
        c = b[6]
        out.append([
            round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
            round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4),
        ] + list(c))
    return out


def recolour_jam(bp, rp, target_rgb):
    diffs = [i for i, (p, q) in enumerate(zip(bp, rp)) if p != q and p[3] > 0]
    mean_lum = sum(bp[i][0] * 0.3 + bp[i][1] * 0.59 + bp[i][2] * 0.11 for i in diffs) / max(1, len(diffs))
    out = list(bp)
    for i in diffs:
        r, g, b, a = bp[i]
        k = (r * 0.3 + g * 0.59 + b * 0.11) / max(1.0, mean_lum)
        out[i] = (
            max(0, min(255, int(round(target_rgb[0] * k)))),
            max(0, min(255, int(round(target_rgb[1] * k)))),
            max(0, min(255, int(round(target_rgb[2] * k)))),
            a,
        )
    return out


def main():
    sheet_path = sys.argv[1] if len(sys.argv) > 1 else None
    w, h, berry = read_png_rgba(os.path.join(ICON_DIR, "berry_jam.png"))
    _, _, elder = read_png_rgba(os.path.join(ICON_DIR, "elderberry_jam.png"))
    crab = recolour_jam(berry, elder, CRAB_APPLE[0])
    cherry = recolour_jam(berry, elder, CHERRY[0])
    write_png_rgba(os.path.join(ICON_DIR, "crab_apple_jam.png"), w, h, crab)
    write_png_rgba(os.path.join(ICON_DIR, "cherry_jam.png"), w, h, cherry)

    out = {
        "_about": "Ground models for crab apple jam and cherry jam, matching their inventory icons (tools/items/fruit_preserves_art.py). Merged over voxel_items.json by VoxelItems.",
        "cherry_jam": finish(jar(CHERRY)),
        "crab_apple_jam": finish(jar(CRAB_APPLE)),
    }
    with open(BOX_FILE, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))

    if sheet_path:
        icons = [berry, elder, crab, cherry]
        scale = 4
        pad = 16
        sw = len(icons) * (w * scale + pad) + pad
        sh = h * scale + pad * 2
        bg = (44, 38, 34, 255)
        canvas = [bg] * (sw * sh)
        for n, px in enumerate(icons):
            ox = pad + n * (w * scale + pad)
            oy = pad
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
                            canvas[(oy + y * scale + dy) * sw + (ox + x * scale + dx)] = c
        write_png_rgba(sheet_path, sw, sh, canvas)
    print("wrote crab_apple_jam and cherry_jam icons + voxel models")


if __name__ == "__main__":
    main()
