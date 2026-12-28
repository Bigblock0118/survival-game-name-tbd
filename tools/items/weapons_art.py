"""Voxel art for the weapons, shields and armour (Kyle, 2026-12-28; docs/roadmap/weapons.md).

Each model is a grid of small cells, y up. From them this script writes
  - the 64x64 inventory icons, `assets/textures/items/<id>.png`, drawn by
    tools/items/voxel_icons.py (the same three-quarter view as the other icons), and
  - the models, `assets/models/voxel_weapons.json`, in voxelized.json's format
    (VoxelItems.VOXEL_WEAPONS). A held weapon has its grip at the origin and its
    head up +Y, with "lie" saying how far to lift it once it is laid flat on the
    ground; everything else is built lying as it lies (no "lie").

Cast metal is drawn in copper and recoloured by the game for a bronze one
(StoneLooks); what is only ever made in bronze is drawn in bronze.

Run from the repository root: python3 -I tools/items/weapons_art.py [SHEET.png]
Run `godot --headless --path . --import` afterwards for new icons.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import voxel_icons   # noqa: E402
from PIL import Image, ImageDraw   # noqa: E402

ICON_DIR = "assets/textures/items"
MODEL_FILE = "assets/models/voxel_weapons.json"

PEELED = [(214, 188, 142), (204, 176, 130), (198, 170, 124), (188, 158, 112)]
SHAFT = [(186, 154, 108), (176, 144, 98), (194, 162, 116)]
SHAFT_D = (150, 118, 78)
BARK = [(128, 94, 64), (140, 104, 70), (112, 82, 56), (156, 118, 82)]
END = (226, 204, 160)
KNOT = (132, 100, 68)
ROOT = [(146, 104, 66), (134, 94, 58), (158, 114, 74), (124, 86, 54)]
CORD = [(176, 146, 100), (150, 122, 82)]
LEATHER = [(134, 92, 58), (124, 84, 52), (144, 100, 64)]
LEATHER_D = (96, 64, 40)
HIDE = [(176, 138, 96), (168, 130, 90), (184, 146, 104), (160, 122, 82)]
HIDE_D = (122, 88, 56)
RIM = [(104, 72, 46), (92, 62, 40)]
PLANK = [(178, 138, 90), (168, 128, 82), (188, 148, 98)]
PLANK_D = (124, 92, 58)
CU, CU_D, CU_L = (194, 117, 69), (153, 87, 51), (224, 156, 98)
BZ, BZ_D, BZ_L = (184, 145, 74), (150, 114, 54), (214, 178, 108)
SAND = [(204, 176, 134), (194, 166, 124), (212, 184, 142)]
SAND_D = [(140, 114, 82), (128, 104, 74)]
CLAY = [(158, 134, 112), (148, 124, 104), (166, 142, 120)]
CLAY_D = [(108, 88, 74), (98, 80, 66)]
PEBBLE = [(150, 146, 140), (138, 134, 128), (164, 160, 152)]
CLOTH = [(214, 202, 168), (204, 192, 158), (222, 210, 178)]
CLOTH_D = (164, 150, 116)


def h(*a):
    v = 2166136261
    for x in a:
        v = ((v ^ (int(x) & 0xffffffff)) * 16777619) & 0xffffffff
    return v >> 3


def pick(cols, *k):
    return cols[h(*k) % len(cols)]


class Model:
    """Cells keyed (x, y, z) of size v metres round the origin."""

    def __init__(self, v):
        self.v = v
        self.c = {}

    def put(self, x, y, z, col):
        self.c[(int(x), int(y), int(z))] = tuple(col)

    def box(self, x0, y0, z0, x1, y1, z1, col):
        """Cells x0..x1-1 and so on; col is a colour or a list to pick from."""
        for x in range(x0, x1):
            for y in range(y0, y1):
                for z in range(z0, z1):
                    self.put(x, y, z, pick(col, x, y, z) if isinstance(col, list) else col)

    def rod(self, y0, y1, r, col, cx=0.0, cz=0.0):
        """An upright round rod of radius r cells round (cx, cz)."""
        m = int(r + 2)
        for y in range(y0, y1):
            for x in range(-m, m):
                for z in range(-m, m):
                    if math.hypot(x + .5 - cx, z + .5 - cz) <= r:
                        self.put(x, y, z, pick(col, x, y // 3, z) if isinstance(col, list) else col)

    def out(self, lie=None):
        mn = [min(k[i] for k in self.c) for i in range(3)]
        d = {"v": self.v, "o": [round(mn[i] * self.v, 4) for i in range(3)],
             "c": [[k[0] - mn[0], k[1] - mn[1], k[2] - mn[2]] + list(c) for k, c in sorted(self.c.items())]}
        if lie is None:   # built lying: on the ground, centred
            nx = max(k[0] for k in self.c) - mn[0] + 1
            nz = max(k[2] for k in self.c) - mn[2] + 1
            d["o"] = [round(-nx * self.v / 2, 4), 0.0, round(-nz * self.v / 2, 4)]
        else:
            # turned flat, its back (+z) is underneath
            d["lie"] = round((max(k[2] for k in self.c) + 1) * self.v, 4)
        d["src"] = "tools/items/weapons_art.py"
        return d


def wrap(g, y0, y1, r, cols):
    """A cord or thong wound round a shaft of radius about r cells."""
    m = int(r + 2)
    for y in range(y0, y1):
        for x in range(-m, m):
            for z in range(-m, m):
                if math.hypot(x + .5, z + .5) <= r:
                    g.put(x, y, z, cols[y % len(cols)])


# --- the first four -------------------------------------------------------

def war_club():
    """A long thick root club for both hands: bark on the shaft, a leather grip, a heavy round root burl for a head."""
    g = Model(0.02)
    for y in range(-24, 34):
        t = (y + 24) / 58.0
        r = 1.35 + 0.75 * max(0.0, t - 0.45) * 1.8
        g.rod(y, y + 1, r, BARK if t < 0.72 else PEELED)
    wrap(g, -20, -8, 2.0, LEATHER + [LEATHER_D])
    wrap(g, 2, 11, 2.0, LEATHER + [LEATHER_D])
    # the burl: a lumpy ball of root wood, wider than the hand
    for x in range(-6, 6):
        for y in range(28, 41):
            for z in range(-6, 6):
                d = math.sqrt((x + .5) ** 2 + ((y + .5 - 34.5) * 0.94) ** 2 + (z + .5) ** 2)
                if d <= 5.3 + (0.45 if h(x // 2, y // 2, z // 2) % 3 == 0 else 0.0):
                    g.put(x, y, z, KNOT if h(x, y, z, 7) % 17 == 0 else pick(ROOT, x // 2, y // 2, z // 2))
    # stubs where the side roots were cut off
    for (sx, sy, sz) in ((5, 35, 0), (-6, 33, 1), (0, 36, 5), (1, 32, -6), (3, 38, 3), (-4, 38, -3)):
        g.box(sx - 1, sy - 1, sz - 1, sx + 1, sy + 1, sz + 1, PEELED[3])
    return g.out(True)


def _round_board(g, r, y_mid, paint):
    for x in range(-int(r) - 1, int(r) + 2):
        for y in range(-int(r) - 1, int(r) + 2):
            d = math.hypot(x + .5, y + .5)
            if d <= r:
                paint(x, y + y_mid, d)


def hide_shield():
    """A round shield of thick rawhide shrunk over a bent wooden hoop and a withy lattice."""
    g = Model(0.025)
    r = 11.6

    def front(x, y, d):
        if d > r - 1.3:
            for z in (-1, 0, 1):
                g.put(x, y, z, pick(RIM, x, y))
            return
        a = math.atan2(y + .5, x + .5)
        col = pick(HIDE, x // 3, y // 3)
        if h(x // 2, y // 2, 5) % 9 == 0:
            col = HIDE_D
        bulge = -1 if d < r * 0.55 else 0   # the hide bellies out in the middle
        g.put(x, y, bulge, col)
        if d >= r * 0.55 - 1.5 and d < r * 0.55:
            g.put(x, y, 0, col)
        if d > r - 2.4 and int((a + math.pi) / math.tau * 28) % 2 == 0:
            g.put(x, y, 0, LEATHER_D)   # lacing round the hoop
    _round_board(g, r, 0, front)
    # the back: two crossed withies and the hand grip
    for i in range(-10, 10):
        for (x, y) in ((i, 0), (0, i), (i, -1), (-1, i)):
            if math.hypot(x + .5, y + .5) < r - 1:
                g.put(x, y, 1, pick(SHAFT, i))
    g.box(-1, -4, 2, 1, 4, 3, LEATHER)
    g.box(-1, -5, 1, 1, -3, 3, LEATHER_D)
    g.box(-1, 3, 1, 1, 5, 3, LEATHER_D)
    return g.out(True)


def wooden_shield():
    """A round shield of split planks, pegged to two battens, with a rawhide rim and a wooden boss over the grip."""
    g = Model(0.025)
    r = 12.6

    def front(x, y, d):
        if d > r - 1.2:
            for z in (-1, 0, 1):
                g.put(x, y, z, pick(HIDE, x, y) if h(x, y) % 4 else HIDE_D)
            return
        seam = (x + 40) % 5 == 0
        for z in (-1, 0):
            g.put(x, y, z, PLANK_D if seam else pick(PLANK, (x + 40) // 5, y // 5))
        if h(x, y // 2, 9) % 13 == 0 and not seam:
            g.put(x, y, -1, PLANK_D)
    _round_board(g, r, 0, front)
    for (x, y, d) in [(x, y, math.hypot(x + .5, y + .5)) for x in range(-5, 5) for y in range(-5, 5)]:
        if d < 4.4:
            g.put(x, y, -2, pick(ROOT, x // 2, y // 2))
        if d < 3.0:
            g.put(x, y, -3, pick(ROOT, x // 2, y // 2, 3))
    for y0 in (-7, 6):
        for x in range(-9, 9):
            g.put(x, y0, 1, pick(SHAFT, x))
            g.put(x, y0 + 1 if y0 < 0 else y0 - 1, 1, SHAFT_D)
            if x % 5 == 0:
                g.put(x, y0, -2, END)   # the pegs through the planks
    g.box(-1, -6, 2, 1, 6, 3, SHAFT)
    return g.out(True)


def _leaf_blade(g, y0, n, w, thick, cols, taper=0.72, waist=0.0):
    """A leaf-shaped double-edged blade in the x-y plane from y0 up, n cells long, half width w."""
    mid, dark, light = cols
    for i in range(n):
        t = i / float(n)
        if t < taper:
            hw = w * (1.0 - waist * math.sin(math.pi * min(1.0, t / (taper * 0.8))))
        else:
            hw = w * (1.0 - (t - taper) / (1.0 - taper)) + 0.35
        for x in range(-int(w) - 2, int(w) + 2):
            ax = abs(x + .5)
            if ax > max(hw, 0.6):
                continue
            edge = ax > hw - 1.0 and hw > 1.1
            for z in range(-thick, thick):
                if edge and thick > 1 and z not in (-1, 0):
                    continue
                g.put(x, y0 + i, z, light if edge else (dark if ax < 1.0 else mid))


def _spear_head(g, y0):
    g.rod(y0 - 5, y0, 1.9, [CU_D, CU])            # the socket or bound tang
    _leaf_blade(g, y0, 15, 3.0, 1, (CU, CU_D, CU_L), taper=0.35)


def copper_spear():
    g = Model(0.02)
    for y in range(-24, 58):
        g.rod(y, y + 1, 1.45, SHAFT)
    wrap(g, 48, 54, 2.1, CORD)
    wrap(g, -4, 4, 1.9, LEATHER)
    _spear_head(g, 58)
    return g.out(True)


# --- the other five -------------------------------------------------------

def _hilt(g, y0, y1, guard_w, cols):
    g.rod(y0, y1, 1.6, LEATHER)
    wrap(g, y0 + 1, y1 - 1, 1.7, LEATHER + [LEATHER_D])
    mid, dark, light = cols
    g.box(-guard_w, y1, -1, guard_w, y1 + 1, 1, dark)
    g.box(-2, y0 - 2, -2, 2, y0, 2, pick(ROOT, 1))


def copper_dagger():
    g = Model(0.0125)
    _hilt(g, -5, 5, 3, (CU, CU_D, CU_L))
    _leaf_blade(g, 6, 19, 2.9, 1, (CU, CU_D, CU_L), taper=0.2)
    return g.out(True)


def bronze_sword():
    g = Model(0.0165)
    _hilt(g, -5, 4, 4, (BZ, BZ_D, BZ_L))
    _leaf_blade(g, 5, 37, 2.9, 1, (BZ, BZ_D, BZ_L), taper=0.72, waist=0.3)
    return g.out(True)


def copper_halberd():
    """A wide pointed blade set crossways through the top of a long pole, held by rivets and lashing."""
    g = Model(0.02)
    for y in range(-30, 56):
        g.rod(y, y + 1, 1.5, SHAFT)
    wrap(g, -6, 6, 2.0, LEATHER)
    wrap(g, 41, 44, 2.2, CORD)
    wrap(g, 52, 55, 2.2, CORD)
    # the blade reaches out toward -x
    n = 17
    for i in range(n):
        t = i / float(n)
        hw = 3.9 * (1.0 - t) ** 0.8 + 0.4
        for y in range(43, 54):
            ay = abs(y + .5 - 48)
            if ay > hw:
                continue
            col = CU_D if ay < 0.8 else (CU_L if ay > hw - 1.0 else CU)
            for z in (-1, 0):
                g.put(-2 - i, y, z, col)
    for (y, z) in ((46, -2), (46, 1), (49, -2), (49, 1)):
        g.put(-1, y, z, CU_L)
        g.put(0, y, z, CU_L)
    g.box(1, 45, -1, 4, 51, 1, CU_D)   # the butt through the pole
    return g.out(True)


def sling():
    """Two braided cords hanging from the hand with a leather pouch between them."""
    g = Model(0.015)
    for y in range(-26, 2):
        t = (2 - y) / 28.0
        off = 0.6 + 2.2 * math.sin(math.pi * min(1.0, t)) * 0.7
        g.put(round(-off) - 1, y, 0, CORD[y % 2])
        g.put(round(off), y, 0, CORD[(y + 1) % 2])
    for x in range(-3, 3):
        for y in range(-31, -26):
            if abs(x + .5) + abs(y + 28.5) * 0.7 > 3.6:
                continue
            for z in (-1, 0, 1):
                if z == 0 and y > -30:
                    continue
                g.put(x, y, z, pick(LEATHER, x, y))
    g.box(-1, 1, -1, 1, 3, 1, CORD)   # the finger loop and the release knot
    return g.out(True)


def sling_stone():
    """A few smooth river pebbles the size of an egg."""
    g = Model(0.0125)
    for k, (cx, cz, r) in enumerate(((-3.2, -1.0, 2.7), (2.8, -2.0, 2.4), (0.6, 3.2, 2.5))):
        for x in range(-8, 8):
            for z in range(-8, 8):
                for y in range(0, 5):
                    if math.sqrt(((x + .5 - cx) / 1.15) ** 2 + (z + .5 - cz) ** 2 + ((y + .5 - r * 0.72) * 1.35) ** 2) <= r:
                        c = pick(PEBBLE, x // 2, y, z // 2, k)
                        g.put(x, y, z, tuple(int(q * (1.0, 0.9, 1.08)[k]) for q in c))
    return g.out()


def _folded_tunic(cols, dark, quilt):
    g = Model(0.025)
    w, d = 9, 7
    for y in range(6):
        for x in range(-w, w):
            for z in range(-d, d):
                if abs(x + .5) > w - 1 and abs(z + .5) > d - 1:
                    continue
                edge = y in (2, 5) and (x in (-w, w - 1) or z in (-d, d - 1))
                col = pick(cols, x // 2, y // 3, z // 2)
                if edge:
                    col = dark
                g.put(x, y, z, col)
    if quilt:
        for x in range(-w, w):
            for z in range(-d, d):
                if (x + 30) % 4 == 0 or (z + 30) % 5 == 0:
                    g.put(x, 5, z, dark)
    else:
        for x in range(-w + 1, w - 1):
            for z in range(-d + 1, d - 1):
                if (z + 30) % 4 == 0:
                    g.put(x, 5, z, dark)          # overlapping plates of hide
                elif (z + 30) % 4 == 1 and (x + 30) % 4 == 1:
                    g.put(x, 6, z, CORD[0])        # the lacing that holds them
    # the neck opening
    for x in range(-3, 3):
        for z in range(-d, -d + 3):
            g.c.pop((x, 5, z), None)
            g.put(x, 4, z, dark)
    return g.out()


def padded_tunic():
    return _folded_tunic(CLOTH, CLOTH_D, True)


def hide_armour():
    return _folded_tunic(LEATHER, LEATHER_D, False)


# --- cast parts and their moulds ------------------------------------------

def _laid(g):
    """An upright (x-y) model laid flat: its y runs along z."""
    m = Model(g.v)
    zmin = min(k[2] for k in g.c)
    for (x, y, z), c in g.c.items():
        m.put(x, z - zmin, y, c)
    return m


def cast_spear_point():
    g = Model(0.015)
    _spear_head(g, 0)
    return _laid(g).out()


def cast_dagger_blade():
    g = Model(0.0125)
    g.box(-1, 0, -1, 1, 5, 1, CU_D)
    _leaf_blade(g, 5, 19, 2.9, 1, (CU, CU_D, CU_L), taper=0.2)
    return _laid(g).out()


def cast_sword_blade():
    g = Model(0.0165)
    g.box(-1, 0, -1, 1, 7, 1, BZ_D)
    _leaf_blade(g, 7, 37, 2.9, 1, (BZ, BZ_D, BZ_L), taper=0.72, waist=0.3)
    return _laid(g).out()


def cast_halberd_blade():
    g = Model(0.018)
    g.box(-2, 0, -1, 2, 4, 1, CU_D)
    _leaf_blade(g, 4, 17, 4.4, 1, (CU, CU_D, CU_L), taper=0.0)
    return _laid(g).out()


def _mould(blade, half_w, length, stone):
    """A flat slab with the hollow of the part cut in its top; the hollow is a cell deep and dark."""
    g = Model(0.025)
    body, dark = (SAND, SAND_D) if stone else (CLAY, CLAY_D)
    for x in range(-half_w, half_w):
        for z in range(length):
            for y in range(4):
                if stone and abs(x + .5) > half_w - 1 and (z < 1 or z >= length - 1):
                    continue
                if y == 3 and blade(x, z):
                    g.put(x, 2, z, pick(dark, x, z))
                    continue
                g.put(x, y, z, pick(body, x // 2, y // 2, z // 2))
    return g.out()


def _spear_hollow(x, z):
    if 2 <= z < 6:
        return abs(x + .5) < 1.0
    return 6 <= z < 15 and abs(x + .5) < max(0.9, 3.0 * (1.0 - (z - 6) / 9.0) + 0.3)


def _dagger_hollow(x, z):
    if 2 <= z < 4:
        return abs(x + .5) < 1.0
    return 4 <= z < 14 and abs(x + .5) < max(0.9, 2.2 * (1.0 - (z - 4) / 10.0) + 0.5)


def _sword_hollow(x, z):
    if 2 <= z < 6:
        return abs(x + .5) < 1.0
    return 6 <= z < 26 and abs(x + .5) < (1.9 if z < 21 else 0.9)


def _halberd_hollow(x, z):
    return 2 <= z < 14 and abs(x + .5) < max(0.9, 3.6 * (1.0 - (z - 2) / 12.0) + 0.3)


HOLLOWS = {"spear": (_spear_hollow, 5, 17), "dagger": (_dagger_hollow, 4, 16),
           "sword": (_sword_hollow, 4, 28), "halberd": (_halberd_hollow, 6, 16)}

FIRST = ["war_club", "hide_shield", "wooden_shield", "copper_spear"]
SECOND = ["copper_dagger", "sling", "sling_stone", "copper_halberd", "bronze_sword", "padded_tunic", "hide_armour"]
PARTS = ["cast_spear_point", "cast_dagger_blade", "cast_sword_blade", "cast_halberd_blade"]
# Icons are drawn laid flat like the tools; a shield is drawn standing, its face to the viewer.
STAND = {"hide_shield", "wooden_shield"}


def models():
    out = {n: globals()[n]() for n in FIRST + SECOND + PARTS}
    for k, (f, w, n) in HOLLOWS.items():
        out[k + "_mould"] = _mould(f, w, n, True)
        out["unfired_%s_mould" % k] = _mould(f, w, n, False)
    return out


def bronzed(d):
    """The model as the game recolours it for a bronze one, for the preview sheet."""
    ramp = {CU: BZ, CU_D: BZ_D, CU_L: BZ_L}
    out = dict(d)
    out["c"] = [c[:3] + list(ramp.get(tuple(c[3:]), tuple(c[3:]))) for c in d["c"]]
    return out


def icon(name, d, size=64):
    if name in STAND:   # its face is -z: turned round to the viewer, then a little aside
        return voxel_icons.render(d, size=size, lay=False, yaw=math.radians(180 - 28), pitch=math.radians(14))
    if "lie" in d:
        return voxel_icons.render(d, size=size)
    return voxel_icons.render(d, size=size, lay=False)


def sheet(ms, names, path, cell=300, cols=3):
    tiles = []
    for n in names:
        tiles.append((n, ms[n]))
        if n in ("copper_spear", "copper_dagger", "copper_halberd"):
            tiles.append((n.replace("copper", "bronze"), bronzed(ms[n])))
    rows = (len(tiles) + cols - 1) // cols
    im = Image.new("RGB", (cols * cell, rows * (cell + 30)), (92, 98, 84))
    dr = ImageDraw.Draw(im)
    for i, (n, d) in enumerate(tiles):
        x, y = i % cols * cell, i // cols * (cell + 30)
        t = icon(n, d, cell)
        im.paste(t, (x, y), t)
        dr.text((x + 10, y + cell + 6), n.replace("_", " "), fill=(240, 236, 220))
    im.save(path)


def main():
    ms = models()
    for n, d in ms.items():
        icon(n, d).save(os.path.join(ICON_DIR, n + ".png"))
    with open(MODEL_FILE, "w") as f:
        f.write('{\n  "_about": "Cell models of the weapons, shields, armour, their cast parts and moulds, in voxelized.json\'s format, merged by VoxelItems. Made by tools/items/weapons_art.py; regenerate, don\'t hand-edit."')
        for n, d in ms.items():
            f.write(',\n  "%s": %s' % (n, json.dumps(d, separators=(",", ":"))))
        f.write("\n}\n")
    if len(sys.argv) > 1:
        sheet(ms, FIRST + SECOND + PARTS + [k + "_mould" for k in HOLLOWS], sys.argv[1])
    print("%d models, %d cells" % (len(ms), sum(len(d["c"]) for d in ms.values())))


if __name__ == "__main__":
    main()
