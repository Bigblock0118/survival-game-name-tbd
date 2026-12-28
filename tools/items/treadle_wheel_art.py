"""Chunky voxel art for the iron-age treadle spinning wheel and its forged iron
flyer and crank (asked for by Block, question 1562 (a), 2026-12-21;
docs/design/spinning-and-weaving.md):
  iron_flyer     forged wrought-iron drive shaft, crank elbow, hub whorl and U-flyer arms
  treadle_wheel  compact Saxony-style treadle wheel with iron crank/flyer, foot treadle, pitman rod and distaff

Writes:
  - assets/textures/items/iron_flyer.png (64x64 RGBA)
  - assets/textures/items/treadle_wheel.png (64x64 RGBA)
  - assets/models/voxel_items_treadle_wheel.json (VoxelItems.VOXEL_TREADLE_WHEEL)
  - Optional preview sheet PNG showing voxel renders + upscaled icons + placed world views

Run from the repository root:
  python -I tools/items/treadle_wheel_art.py [PREVIEW.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFilter   # noqa: E402

try:
    import voxel_icons as _vi   # noqa: E402
except ImportError:
    _vi = None


class Grid:
    """Minimal voxel cell grid compatible with moor_art.Grid (no numpy needed)."""
    def __init__(self, v=0.02):
        self.v = v
        self.c = {}

    def put(self, x, y, z, col):
        self.c[(int(x), int(y), int(z))] = tuple(int(k) for k in col)

    def cells(self):
        if not self.c:
            return {"v": self.v, "o": [0.0, 0.0, 0.0], "c": []}
        xs = [k[0] for k in self.c]
        ys = [k[1] for k in self.c]
        zs = [k[2] for k in self.c]
        cx = (min(xs) + max(xs) + 1) * 0.5 * self.v
        cz = (min(zs) + max(zs) + 1) * 0.5 * self.v
        oy = -min(ys) * self.v
        return {
            "v": self.v,
            "o": [round(-cx, 5), round(oy, 5), round(-cz, 5)],
            "c": sorted([x, y, z, r, g, b] for (x, y, z), (r, g, b) in self.c.items()),
        }

    def boxes(self):
        d = self.cells()
        v = d["v"]
        ox, oy, oz = d["o"]
        out = []
        # Greedy merge along x for compact box lists.
        by_yz = {}
        for x, y, z, r, g, b in d["c"]:
            by_yz.setdefault((y, z, r, g, b), []).append(x)
        for (y, z, r, g, b), xs in sorted(by_yz.items()):
            xs.sort()
            x0 = x1 = xs[0]
            for x in xs[1:]:
                if x == x1 + 1:
                    x1 = x
                else:
                    out.append([
                        round(ox + x0 * v, 4), round(oy + y * v, 4), round(oz + z * v, 4),
                        round(ox + (x1 + 1) * v, 4), round(oy + (y + 1) * v, 4), round(oz + (z + 1) * v, 4),
                        r, g, b,
                    ])
                    x0 = x1 = x
            out.append([
                round(ox + x0 * v, 4), round(oy + y * v, 4), round(oz + z * v, 4),
                round(ox + (x1 + 1) * v, 4), round(oy + (y + 1) * v, 4), round(oz + (z + 1) * v, 4),
                r, g, b,
            ])
        return out


_FACES = {
    (1, 0, 0): [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)],
    (-1, 0, 0): [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)],
    (0, 1, 0): [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)],
    (0, -1, 0): [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)],
    (0, 0, 1): [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)],
    (0, 0, -1): [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)],
}


def _rot_pt(p, cy, sy, cp, sp):
    x, y, z = p
    x1 = x * cy + z * sy
    z1 = -x * sy + z * cy
    y2 = y * cp - z1 * sp
    z2 = y * sp + z1 * cp
    return (x1, y2, z2)


def render_voxel(d, size=64, ss=4, yaw=math.radians(45), pitch=math.radians(30), lay=False,
                 light=(0.62, 1.0, 0.82), margin=0.1, shadow=0.55):
    if _vi is not None:
        return _vi.render(d, size=size, ss=ss, yaw=yaw, pitch=pitch, lay=lay, light=light, margin=margin, shadow=shadow)
    v = d["v"]
    ox, oy, oz = d["o"]
    filled = {(c[0], c[1], c[2]) for c in d["c"]}
    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    polys = []
    min_x = min_y = 1e9
    max_x = max_y = -1e9
    for c in d["c"]:
        px, py, pz = c[0], c[1], c[2]
        col = (c[3], c[4], c[5])
        for n, cs in _FACES.items():
            if (px + n[0], py + n[1], pz + n[2]) in filled:
                continue
            wn = _rot_pt(n, cy, sy, cp, sp)
            if wn[2] <= 1e-6:
                continue
            pts = []
            zsum = 0.0
            for dx, dy, dz in cs:
                wx = (px + dx) * v + ox
                wy = (py + dy) * v + oy
                wz = (pz + dz) * v + oz
                if lay:
                    wy, wz = -wz, wy
                rp = _rot_pt((wx, wy, wz), cy, sy, cp, sp)
                pts.append(rp)
                zsum += rp[2]
                if rp[0] < min_x:
                    min_x = rp[0]
                if rp[0] > max_x:
                    max_x = rp[0]
                if rp[1] < min_y:
                    min_y = rp[1]
                if rp[1] > max_y:
                    max_y = rp[1]
            polys.append((zsum * 0.25, pts, wn, col))
    polys.sort(key=lambda q: q[0])
    S = size * ss
    span = max(max_x - min_x, max_y - min_y, 1e-4) / (1.0 - 2.0 * margin)
    cx = (min_x + max_x) * 0.5
    cy_mid = (min_y + max_y) * 0.5
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dr = ImageDraw.Draw(img)
    for _, pts, wn, col in polys:
        up, side = wn[1], wn[0]
        if up > 0.5:
            k = light[1]
        elif side < 0:
            k = light[2]
        elif side > 0.5:
            k = light[0]
        else:
            k = (light[0] + light[2]) * 0.5
        if up < -0.5:
            k = 0.5
        rc = (min(255, int(col[0] * k)), min(255, int(col[1] * k)), min(255, int(col[2] * k)), 255)
        xy = [((p[0] - cx) / span * S + S * 0.5, -(p[1] - cy_mid) / span * S + S * 0.5) for p in pts]
        dr.polygon(xy, fill=rc)
    if shadow > 0:
        alpha = img.getchannel("A")
        halo = alpha.filter(ImageFilter.MaxFilter(max(3, ss * 2 + 1)))
        halo = halo.filter(ImageFilter.GaussianBlur(max(1, ss)))
        halo_img = Image.new("RGBA", (S, S), (18, 14, 12, 0))
        halo_img.putalpha(halo.point(lambda a: int(a * shadow * 0.6)))
        halo_img.alpha_composite(img)
        img = halo_img
    return img.resize((size, size), Image.NEAREST if ss == 1 else Image.LANCZOS)

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_treadle_wheel.json"

WOOD = [(150, 112, 74), (132, 98, 64), (168, 128, 86)]
DARK = [(104, 78, 52), (92, 68, 46)]
IRON = [(104, 102, 106), (92, 90, 96), (122, 122, 128)]
IRON_BRIGHT = [(172, 174, 180), (152, 154, 160)]
BAND = [(196, 164, 112), (176, 146, 98)]
HOLE = (44, 42, 46)


def _h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (x & 0xffffffff)) * 16777619) & 0xffffffff
    return v


def pick(cols, *k):
    return cols[_h(*k) % len(cols)]


def box(g, x0, y0, z0, x1, y1, z1, cols):
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            for z in range(z0, z1 + 1):
                g.put(x, y, z, pick(cols, x, y, z))


def line(g, a, b, cols, rad=0):
    x0, y0, z0 = a
    x1, y1, z1 = b
    steps = max(abs(x1 - x0), abs(y1 - y0), abs(z1 - z0), 1) * 2
    for i in range(steps + 1):
        t = i / steps
        px = round(x0 + (x1 - x0) * t)
        py = round(y0 + (y1 - y0) * t)
        pz = round(z0 + (z1 - z0) * t)
        for dx in range(-rad, rad + 1):
            for dy in range(-rad, rad + 1):
                for dz in range(-rad, rad + 1):
                    if dx * dx + dy * dy + dz * dz <= rad * rad + (1 if rad == 0 else 0):
                        g.put(px + dx, py + dy, pz + dz, pick(cols, px + dx, py + dy, pz + dz))


def iron_flyer():
    """Forged iron flyer and crank assembly (~32 cm long, lying flat for the icon)."""
    g = Grid(0.015)
    # Main drive shaft along x.
    for x in range(-10, 10):
        g.put(x, 1, 0, pick(IRON_BRIGHT, x, 1, 0))
        g.put(x, 2, 0, pick(IRON, x, 2, 0))
    # Drive whorl collar near x = 4.
    box(g, 3, 0, -2, 5, 3, 2, IRON)
    # Flyer cross-bridge at x = 0.
    box(g, 0, 0, -4, 1, 3, 4, IRON)
    # Two curved U-shaped flyer arms reaching back along -x.
    for z in (-4, 4):
        for x in range(-8, 1):
            g.put(x, 1, z, pick(IRON_BRIGHT, x, z))
            g.put(x, 2, z, pick(IRON, x, z))
        # Eye hooks at tips of arms.
        g.put(-8, 1, z + (1 if z < 0 else -1), pick(IRON_BRIGHT, z))
    # Punched spindle eye at cross-bridge centre.
    g.put(0, 3, 0, HOLE)
    # Small crank elbow at x = 9..12.
    box(g, 9, 1, 0, 11, 2, 3, IRON)
    box(g, 11, 1, 3, 13, 2, 3, IRON_BRIGHT)
    return g


def treadle_wheel():
    """Compact Saxony-style treadle wheel matching SpinningWheelModel.build_treadle
    (cell 0.02 m -> ~1.1 m wide, ~1.22 m tall with distaff)."""
    g = Grid(0.025)
    # Bench: x in -18..18, y = 16..18, z in -5..5
    box(g, -18, 16, -5, 18, 18, 5, WOOD)
    # Three splayed legs.
    line(g, (-15, 16, -4), (-18, 0, -6), DARK, 1)
    line(g, (-15, 16, 4), (-18, 0, 6), DARK, 1)
    line(g, (15, 16, 0), (18, 0, 0), DARK, 1)
    # Stretchers and hinged foot treadle with iron wear plate.
    line(g, (-16, 5, -5), (-16, 5, 5), DARK, 0)
    line(g, (-16, 5, 0), (16, 5, 0), DARK, 0)
    box(g, -12, 4, -2, 10, 5, 2, WOOD)
    box(g, 7, 4, -2, 10, 5, 2, IRON)
    # Twin wheel uprights & iron bearings.
    wx, wy, wr = 9, 31, 12
    for z in (-4, 4):
        box(g, wx - 1, 18, z - 1, wx + 1, wy + 2, z + 1, WOOD)
        box(g, wx - 1, wy - 1, z - 1, wx + 1, wy + 1, z + 1, IRON)
    # Iron crank axle.
    line(g, (wx, wy, -5), (wx, wy, 6), IRON_BRIGHT, 0)
    # Spoked drive wheel (rim + 8 spokes + iron hub + crank pin).
    for s in range(48):
        a = math.tau * s / 48.0
        px = round(wx + math.cos(a) * wr)
        py = round(wy + math.sin(a) * wr)
        for dx in (-1, 0):
            for dy in (-1, 0):
                g.put(px + dx, py + dy, 0, pick(WOOD, px, py))
    for k in range(8):
        a = math.tau * k / 8.0
        ex = round(wx + math.cos(a) * (wr - 1))
        ey = round(wy + math.sin(a) * (wr - 1))
        line(g, (wx, wy, 0), (ex, ey, 0), DARK, 0)
    box(g, wx - 2, wy - 2, -2, wx + 2, wy + 2, 2, IRON)
    line(g, (wx, wy, 5), (wx + 2, wy - 3, 6), IRON_BRIGHT, 0)
    # Pitman rod from treadle iron wear plate up to crank pin, clearing the bench front.
    line(g, (wx - 1, 6, 3), (wx - 1, 6, 6), IRON, 0)
    line(g, (wx - 1, 6, 6), (wx + 2, wy - 3, 6), DARK, 0)
    # Mother-of-all riser, maiden posts, iron flyer, wooden bobbin, whorl.
    fx, fy = -13, 34
    box(g, fx - 4, 18, -2, fx + 5, 22, 2, WOOD)
    box(g, fx - 4, 22, -1, fx - 3, fy + 2, 1, WOOD)
    box(g, fx + 3, 22, -1, fx + 4, fy + 2, 1, WOOD)
    line(g, (fx - 6, fy, 0), (fx + 6, fy, 0), IRON_BRIGHT, 0)
    # Iron U-flyer arms.
    box(g, fx + 2, fy - 3, -1, fx + 3, fy + 3, 1, IRON)
    line(g, (fx + 2, fy + 3, 0), (fx - 3, fy + 3, 0), IRON_BRIGHT, 0)
    line(g, (fx + 2, fy - 3, 0), (fx - 3, fy - 3, 0), IRON_BRIGHT, 0)
    # Wooden bobbin & iron drive whorl.
    box(g, fx - 2, fy - 1, -1, fx + 1, fy + 1, 1, WOOD)
    box(g, fx + 4, fy - 2, -2, fx + 5, fy + 2, 2, IRON)
    # Drive cord band from whorl to wheel rim.
    line(g, (fx + 4, fy + 2, 0), (wx, wy + wr, 0), BAND, 0)
    line(g, (fx + 4, fy - 2, 0), (wx, wy - wr, 0), BAND, 0)
    # Distaff post.
    line(g, (fx + 4, 18, -5), (fx + 4, fy + 12, -5), DARK, 0)
    return g


def main():
    flyer = iron_flyer()
    wheel = treadle_wheel()
    flyer_c = flyer.cells()
    wheel_c = wheel.cells()

    render_voxel(flyer_c, size=64, ss=4, lay=False, yaw=math.radians(35), pitch=math.radians(28)).save(
        os.path.join(ICON_DIR, "iron_flyer.png")
    )
    render_voxel(wheel_c, size=64, ss=4, lay=False, yaw=math.radians(32), pitch=math.radians(18)).save(
        os.path.join(ICON_DIR, "treadle_wheel.png")
    )

    boxes = {
        "_about": "Ground box models of the iron flyer and treadle spinning wheel (tools/items/treadle_wheel_art.py). Merged over voxel_items.json by VoxelItems.",
        "iron_flyer": flyer.boxes(),
        "treadle_wheel": wheel.boxes(),
    }
    with open(BOX_FILE, "w", encoding="utf-8") as f:
        f.write("{\n" + ",\n".join('  "%s": %s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in boxes.items()) + "\n}\n")
    print("iron_flyer:", len(flyer_c["c"]), "cells,", len(boxes["iron_flyer"]), "boxes")
    print("treadle_wheel:", len(wheel_c["c"]), "cells,", len(boxes["treadle_wheel"]), "boxes")

    if len(sys.argv) > 1:
        sheet_path = sys.argv[1]
        os.makedirs(os.path.dirname(os.path.abspath(sheet_path)), exist_ok=True)
        W, H = 1080, 520
        sheet = Image.new("RGBA", (W, H), (228, 222, 208, 255))
        dr = ImageDraw.Draw(sheet)

        # Panel 1: Iron flyer 3/4 + 64px icon.
        sheet.alpha_composite(render_voxel(flyer_c, size=240, ss=2, lay=False, yaw=math.radians(35), pitch=math.radians(28)), (20, 30))
        dr.text((34, 12), "Iron flyer and crank (forged from 1 iron bar)", fill=(40, 34, 28, 255))
        ic_f = Image.open(os.path.join(ICON_DIR, "iron_flyer.png")).convert("RGBA").resize((128, 128), Image.NEAREST)
        sheet.alpha_composite(ic_f, (76, 300))
        dr.text((92, 438), "64x64 icon (2x)", fill=(70, 62, 54, 255))

        # Panel 2: Treadle wheel 3/4 view + 64px icon.
        sheet.alpha_composite(render_voxel(wheel_c, size=310, ss=2, lay=False, yaw=math.radians(32), pitch=math.radians(18)), (320, 30))
        dr.text((350, 12), "Treadle spinning wheel (3/4 front view)", fill=(40, 34, 28, 255))
        ic_w = Image.open(os.path.join(ICON_DIR, "treadle_wheel.png")).convert("RGBA").resize((128, 128), Image.NEAREST)
        sheet.alpha_composite(ic_w, (410, 355))
        dr.text((426, 488), "64x64 icon (2x)", fill=(70, 62, 54, 255))

        # Panel 3: Treadle wheel alternate angle showing crank, treadle & pitman rod.
        sheet.alpha_composite(render_voxel(wheel_c, size=310, ss=2, lay=False, yaw=math.radians(-145), pitch=math.radians(14)), (700, 30))
        dr.text((718, 12), "Treadle wheel (rear/side view: distaff & frame)", fill=(40, 34, 28, 255))

        # Side view inset at lower right.
        sheet.alpha_composite(render_voxel(wheel_c, size=180, ss=2, lay=False, yaw=math.radians(0), pitch=math.radians(6)), (765, 330))
        dr.text((792, 496), "Front profile", fill=(70, 62, 54, 255))

        sheet.save(sheet_path)
        print("preview saved:", sheet_path)


if __name__ == "__main__":
    main()
