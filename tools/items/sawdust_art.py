"""Chunky voxel art for sawdust (Block, question 3531 (a)).

Draws a 64x64 isometric voxel pile icon (`assets/textures/items/sawdust.png`),
exports matching ground model boxes to `assets/models/voxel_items_sawdust.json`, and
optionally writes a preview sheet beside `tinder_bundle.png` and
`wood_scraps.png` (pure Python stdlib, no Pillow required).

usage (from the repository root):
  python3 tools/items/sawdust_art.py [SHEET.png]
"""
import json
import math
import os
import struct
import sys
import zlib

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_sawdust.json"

# Warm pale wood-dust shades
BASE = (212, 184, 132)
LIGHT = (232, 206, 156)
MID = (196, 166, 114)
DARK = (170, 140, 92)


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


def pile_boxes():
    """Stepped mound of sawdust in centimetres, plus stray grains around the base."""
    return [
        [-5.2, 0.0, -5.2, 5.2, 1.0, 5.2, DARK],
        [-4.2, 1.0, -4.2, 4.2, 2.0, 4.2, MID],
        [-3.0, 2.0, -3.0, 3.0, 3.0, 3.0, BASE],
        [-1.8, 3.0, -1.8, 1.8, 3.9, 1.8, LIGHT],
        [-0.8, 3.9, -0.8, 0.8, 4.5, 0.8, LIGHT],
        [-6.4, 0.0, 2.2, -5.4, 0.5, 3.2, MID],
        [5.4, 0.0, -2.4, 6.4, 0.5, -1.4, BASE],
        [2.0, 0.0, 5.4, 3.0, 0.5, 6.4, LIGHT],
    ]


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


def render_icon(boxes, size=64):
    """Simple painter's-order isometric renderer for chunky voxel boxes."""
    px = [(0, 0, 0, 0)] * (size * size)
    zbuf = [-1e9] * (size * size)
    scale = 3.6
    ox, oy = size * 0.5, size * 0.68

    def shade(col, factor):
        return (
            max(0, min(255, int(round(col[0] * factor)))),
            max(0, min(255, int(round(col[1] * factor)))),
            max(0, min(255, int(round(col[2] * factor)))),
            255,
        )

    def proj(x, y, z):
        sx = ox + (x - z) * 0.866 * scale
        sy = oy + (x + z) * 0.45 * scale - y * 0.95 * scale
        depth = x + z + y * 0.01
        return sx, sy, depth

    def draw_tri(p0, p1, p2, col):
        minx = max(0, int(math.floor(min(p0[0], p1[0], p2[0]))))
        maxx = min(size - 1, int(math.ceil(max(p0[0], p1[0], p2[0]))))
        miny = max(0, int(math.floor(min(p0[1], p1[1], p2[1]))))
        maxy = min(size - 1, int(math.ceil(max(p0[1], p1[1], p2[1]))))
        denom = (p1[1] - p2[1]) * (p0[0] - p2[0]) + (p2[0] - p1[0]) * (p0[1] - p2[1])
        if abs(denom) < 1e-6:
            return
        for py in range(miny, maxy + 1):
            for px_i in range(minx, maxx + 1):
                cx_p, cy_p = px_i + 0.5, py + 0.5
                w0 = ((p1[1] - p2[1]) * (cx_p - p2[0]) + (p2[0] - p1[0]) * (cy_p - p2[1])) / denom
                w1 = ((p2[1] - p0[1]) * (cx_p - p2[0]) + (p0[0] - p2[0]) * (cy_p - p2[1])) / denom
                w2 = 1.0 - w0 - w1
                if w0 >= -1e-4 and w1 >= -1e-4 and w2 >= -1e-4:
                    d = w0 * p0[2] + w1 * p1[2] + w2 * p2[2]
                    idx = py * size + px_i
                    if d > zbuf[idx]:
                        zbuf[idx] = d
                        px[idx] = col

    def draw_quad(a, b, c, d, col):
        draw_tri(a, b, c, col)
        draw_tri(a, c, d, col)

    for x0, y0, z0, x1, y1, z1, col in boxes:
        p010 = proj(x0, y1, z0)
        p110 = proj(x1, y1, z0)
        p111 = proj(x1, y1, z1)
        p011 = proj(x0, y1, z1)
        p100 = proj(x1, y0, z0)
        p101 = proj(x1, y0, z1)
        p001 = proj(x0, y0, z1)
        draw_quad(p010, p110, p111, p011, shade(col, 1.04))  # top
        draw_quad(p110, p111, p101, p100, shade(col, 0.88))  # +x face
        draw_quad(p011, p111, p101, p001, shade(col, 0.74))  # +z face
    return px


def main():
    sheet_path = sys.argv[1] if len(sys.argv) > 1 else None
    boxes = pile_boxes()
    px = render_icon(boxes, 64)
    write_png_rgba(os.path.join(ICON_DIR, "sawdust.png"), 64, 64, px)

    out = {
        "_about": "Ground model for sawdust, matching its inventory icon (tools/items/sawdust_art.py). Merged over voxel_items.json by VoxelItems.",
        "sawdust": finish(boxes),
    }
    with open(BOX_FILE, "w", encoding="utf-8") as f:
        json.dump(out, f, indent=None, separators=(",", ":"))

    if sheet_path:
        _, _, tb = read_png_rgba(os.path.join(ICON_DIR, "tinder_bundle.png"))
        _, _, ws = read_png_rgba(os.path.join(ICON_DIR, "wood_scraps.png"))
        icons = [tb, ws, px]
        w, h, scale, pad = 64, 64, 4, 16
        sw = len(icons) * (w * scale + pad) + pad
        sh = h * scale + pad * 2
        bg = (44, 38, 34, 255)
        canvas = [bg] * (sw * sh)
        for n, ic in enumerate(icons):
            ox = pad + n * (w * scale + pad)
            oy = pad
            for y in range(h):
                for x in range(w):
                    sr, sg, sb, sa = ic[y * w + x]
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
    print("wrote sawdust icon + voxel model")


if __name__ == "__main__":
    main()
