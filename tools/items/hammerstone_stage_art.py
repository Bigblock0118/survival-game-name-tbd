"""The cobble in the hand as it is struck into a hammerstone (Block, 2026-12-28:
"Each hit gives a crack, some chips and a change in the stone's shape, and about
four hits finish it").

Three stages for each rock a hammerstone is struck from: the cobble trimmed step
by step toward the hammerstone's squat loaf, with pale fresh scars where pieces
came off, a dark crack that grows with each blow, and ends battered pale from
the second blow on. The fourth blow gives the hammerstone's own model. Keys
"<rock>_cobble_strike<n>", one line each in assets/models/voxel_items_extra.json.

usage (from the repository root):
  python3 -I tools/items/hammerstone_stage_art.py [PREVIEW.png]
"""
import json
import os
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "tools", "items"))
import bank_cobble_art as cobble   # noqa: E402
import voxel_icons   # noqa: E402

V = cobble.V
ROCKS = ["granite", "quartzite", "basalt"]
STAGES = 3
# The hammerstone's half-sizes (m), long side along x (tools/items/hammerstone_art.py).
LOAF = (0.064, 0.044, 0.044)


def noise(k, salt):
    return (((k[0] * 73856093) ^ (k[1] * 19349663) ^ (k[2] * 83492791) ^ (salt * 2654435761)) & 0xffff) / 65535.0


def base_cells(rock):
    name = rock + "_cobble"
    return cobble.cells(name, cobble.STONES if name in cobble.STONES else cobble.EGGS)


def bounds(c):
    lo = [min(k[q] for k in c) for q in range(3)]
    hi = [max(k[q] for k in c) + 1 for q in range(3)]
    mid = [(lo[q] + hi[q]) / 2.0 for q in range(3)]
    half = [(hi[q] - lo[q]) / 2.0 * V for q in range(3)]
    return mid, half


def surface(c, k):
    return any((k[0] + d[0], k[1] + d[1], k[2] + d[2]) not in c
               for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)))


def mix(a, b, t):
    return tuple(int(round(a[q] + (b[q] - a[q]) * t)) for q in range(3))


def stage_cells(rock, n):
    """The cobble after n blows."""
    start = base_cells(rock)
    mid, half = bounds(start)
    t = n / (STAGES + 0.6)
    size = [half[q] + (LOAF[q] - half[q]) * t for q in range(3)]
    power = 2.6 + 1.4 * t   # the ends grow flatter
    out = {}
    for k, col in start.items():
        p = [(k[q] + 0.5 - mid[q]) * V / size[q] for q in range(3)]
        round_side = (p[1] * p[1] + p[2] * p[2]) ** 0.5
        reach = abs(p[0]) ** power + round_side ** 2.4
        if reach <= 1.28 - 0.3 * t + 0.34 * (noise((k[0] // 2, k[1] // 2, k[2] // 2), 3) - 0.5):
            out[k] = col
    pale = mix(start_tone(start), (238, 236, 230), 0.55)
    for k in list(out):
        if not surface(out, k):
            continue
        fresh = any((k[0] + d[0], k[1] + d[1], k[2] + d[2]) in start and (k[0] + d[0], k[1] + d[1], k[2] + d[2]) not in out
                    for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)))
        if fresh:   # a scar where a piece came off
            out[k] = mix(out[k], pale, 0.35 + 0.25 * noise((k[0] // 2, k[1] // 2, k[2] // 2), 5))
        end = abs((k[0] + 0.5 - mid[0]) * V) / size[0]
        if n >= 2 and end > (0.86 if n == 2 else 0.78):   # battered striking ends
            out[k] = mix(out[k], pale, 0.75)
    crack(out, mid, size, n)
    return out


def start_tone(c):
    return tuple(sum(v[q] for v in c.values()) / len(c) for q in range(3))


def crack(c, mid, size, n):
    """A jagged dark line round the stone, one more quarter of it with each blow."""
    dark = mix(start_tone(c), (20, 18, 16), 0.62)
    steps = 40 * n
    import math
    for s in range(steps):
        a = math.radians(-30.0 + s * (110.0 * n / steps))   # round the long axis
        x = (-0.16 + 0.34 * (s / steps)) + 0.07 * ((s // 4) % 2) + 0.04 * ((s // 9) % 2)
        for r in [1.25 - 0.02 * i for i in range(50)]:   # from outside in: the first cell met is the skin
            k = (int(math.floor(mid[0] + x * size[0] / V)),
                 int(math.floor(mid[1] + r * math.cos(a) * size[1] / V)),
                 int(math.floor(mid[2] + r * math.sin(a) * size[2] / V)))
            if k in c:
                c[k] = dark
                break


def entry(c):
    d = cobble.entry(c)
    d["src"] = "tools/items/hammerstone_stage_art.py"
    return d


def main():
    for rock in ROCKS:
        for n in range(1, STAGES + 1):
            key = "%s_cobble_strike%d" % (rock, n)
            d = entry(stage_cells(rock, n))
            cobble.write_line(key, d)
            print(key + ":", len(d["c"]), "cells")
    if len(sys.argv) > 1:
        preview(sys.argv[1])


def preview(path):
    """Each rock: the raw cobble, after 1, 2 and 3 blows, and the hammerstone."""
    from PIL import Image, ImageDraw, ImageFont
    ham = json.load(open("assets/models/voxelized.json"))["hammerstone"]
    labels = ["Raw cobble", "Blow 1", "Blow 2", "Blow 3", "Blow 4: hammerstone"]
    cell, left, top = 300, 140, 50
    sheet = Image.new("RGBA", (left + cell * len(labels), top + 270 * len(ROCKS)), (226, 220, 206, 255))
    dr = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.load_default(size=22)
    except TypeError:
        font = ImageFont.load_default()
    for n, label in enumerate(labels):
        dr.text((left + cell * n + 40, 14), label, fill=(40, 34, 28, 255), font=font)
    for r, rock in enumerate(ROCKS):
        dr.text((14, top + 270 * r + 125), rock.capitalize(), fill=(40, 34, 28, 255), font=font)
        row = [entry(base_cells(rock))] + [entry(stage_cells(rock, n)) for n in range(1, STAGES + 1)] + [ham]
        for c, d in enumerate(row):
            sheet.alpha_composite(voxel_icons.render(d, size=270, ss=2, span_m=0.2), (left + cell * c, top + 270 * r))
    sheet.save(path)
    print("preview", path)


if __name__ == "__main__":
    main()
