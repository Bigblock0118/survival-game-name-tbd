"""Voxel art for the coast's beachcombing and salt items (asked for by Kyle,
2026-12-24, questions 4950 to 4952): driftwood, the shell fishhook and its
line, shell beads and a string of them, and the salt pan (unfired and fired).

Box models of the items lying on the ground (assets/models/
voxel_items_coast.json, merged over voxel_items.json by VoxelItems) and their
64 px icons (assets/textures/items/<id>.png), rendered from them with
tools/items/voxel_icons.py in the look of the other voxel icons.

Run from the repository root:
    python3 -I tools/items/coast_art.py [SHEET.png]
then `godot --headless --path . --import`.
"""
import json
import math
import os
import random
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import voxel_icons  # noqa: E402

ITEMS = "assets/textures/items/"
OUT = "assets/models/voxel_items_coast.json"


class Vox:
    """Cells of size v (metres); boxes() gives voxel_items' box list centred
    on x and z with its base at y = 0 (as sea_life_art.py)."""

    def __init__(self, v, seed):
        self.v = v
        self.c = {}
        self.r = random.Random(seed)

    def put(self, x, y, z, col):
        self.c[(x, y, z)] = col if not isinstance(col, list) else self.r.choice(col)

    def boxes(self):
        xs = [k[0] for k in self.c]; zs = [k[2] for k in self.c]; ys = [k[1] for k in self.c]
        ox = (min(xs) + max(xs) + 1) / 2.0
        oz = (min(zs) + max(zs) + 1) / 2.0
        oy = min(ys)
        v = self.v
        out = []
        for (x, y, z), c in sorted(self.c.items()):
            out.append([round((x - ox) * v, 4), round((y - oy) * v, 4), round((z - oz) * v, 4),
                        round((x - ox + 1) * v, 4), round((y - oy + 1) * v, 4), round((z - oz + 1) * v, 4)] + list(c))
        return out


# Sea-worn wood: silver grey with a warm grain, darker in the checks.
DRIFT = [(176, 170, 156), (162, 156, 142), (188, 182, 168), (150, 142, 128)]
DRIFT_DARK = [(118, 110, 98), (104, 98, 88)]
DRIFT_END = [(196, 184, 160), (184, 170, 146)]
SHELL_OUT = [(52, 58, 82), (44, 50, 72), (62, 68, 94)]
NACRE = [(196, 200, 214), (214, 214, 226), (180, 186, 204)]
BEAD = [(226, 222, 228), (206, 204, 214), (236, 232, 236)]
BEAD_BLUE = [(150, 160, 188), (130, 142, 172)]
CORD = [(168, 150, 108), (152, 134, 96), (180, 162, 118)]
CLAY_RAW = [(150, 148, 142), (138, 136, 130), (160, 158, 150)]
CLAY_FIRED = [(186, 128, 92), (172, 116, 82), (198, 140, 100)]
SALT = [(236, 234, 226), (222, 220, 212)]


def driftwood(seed):
    """Two crooked, barkless sea-worn sticks, one with a stub of a branch."""
    m = Vox(0.02, seed)
    for k, (z0, length, bend) in enumerate([(0, 20, 0.12), (4, 15, -0.18)]):
        y = 0 if k == 0 else 1
        for t in range(length):
            x = t
            z = z0 + int(round(math.sin(t / length * math.pi) * bend * length))
            col = DRIFT_END if t in (0, length - 1) else (DRIFT_DARK if m.r.random() < 0.12 else DRIFT)
            m.put(x, y, z, col)
            if 2 < t < length - 3:
                m.put(x, y, z + 1, DRIFT if m.r.random() < 0.85 else DRIFT_DARK)
                if k == 0:
                    m.put(x, y + 1, z, DRIFT)
            if k == 0 and t == length // 3:
                for s in range(1, 4):
                    m.put(x + s, y + 1, z - s, DRIFT)
    return m.boxes()


def shell_hook():
    """A J-shaped hook ground from a mussel shell: blue-black outside, nacre inside."""
    m = Vox(0.002, 41)
    pts = [(0, 14), (0, 13), (0, 12), (0, 11), (0, 10), (0, 9), (0, 8), (0, 7), (0, 6), (0, 5), (0, 4),
           (1, 3), (2, 2), (3, 1), (4, 1), (5, 1), (6, 2), (7, 3), (7, 4), (7, 5), (6, 6)]
    for i, (x, z) in enumerate(pts):
        m.put(x, 0, z, SHELL_OUT)
        m.put(x, 1, z, NACRE)
        if i < 3:
            m.put(x + 1, 0, z, SHELL_OUT)   # the knob the line is tied round
            m.put(x + 1, 1, z, NACRE)
    return m.boxes()


def hook_line():
    """A coil of cord with the shell hook lying at its end."""
    m = Vox(0.004, 42)
    for a in range(48):
        ang = a / 48 * math.tau
        for r in (6, 7):
            m.put(int(round(math.cos(ang) * r)), 0, int(round(math.sin(ang) * r)), CORD)
    for t in range(5):
        m.put(8 + t, 0, 0, CORD)
    for (x, z) in [(13, 0), (14, 0), (15, 0), (16, 0), (17, 1), (17, 2), (16, 3), (15, 3)]:
        m.put(x, 0, z, SHELL_OUT)
        m.put(x, 1, z, NACRE)
    return m.boxes()


def beads():
    """A small heap of round shell discs, each bored through the middle."""
    m = Vox(0.002, 43)
    spots = [(0, 0, 0), (5, 0, 1), (2, 0, 5), (7, 0, 6), (-3, 0, 4), (3, 2, 2)]
    for (bx, by, bz) in spots:
        for dx in range(-2, 3):
            for dz in range(-2, 3):
                if abs(dx) == 2 and abs(dz) == 2:
                    continue
                if dx == 0 and dz == 0:
                    continue   # the hole
                m.put(bx + dx, by, bz + dz, BEAD if m.r.random() < 0.8 else BEAD_BLUE)
                if by == 0:
                    m.put(bx + dx, 1, bz + dz, BEAD)
    return m.boxes()


def bead_string():
    """A loop of cord strung with shell beads, its knotted ends together."""
    m = Vox(0.004, 44)
    n = 60
    for a in range(n):
        ang = a / n * math.tau
        x = int(round(math.cos(ang) * 11))
        z = int(round(math.sin(ang) * 8))
        bead = (a % 5) in (0, 1, 2) and a < n - 6
        if bead:
            m.put(x, 0, z, BEAD)
            m.put(x, 1, z, BEAD if m.r.random() < 0.85 else BEAD_BLUE)
        else:
            m.put(x, 0, z, CORD)
    for t in range(4):
        m.put(12 + t, 0, -1 + (t % 2), CORD)
    return m.boxes()


def salt_pan(cols, salt=False):
    """A wide, shallow clay pan with a low rim, oval, standing on the ground."""
    m = Vox(0.02, 45)
    rx, rz = 11, 8
    for x in range(-rx, rx + 1):
        for z in range(-rz, rz + 1):
            d = (x / rx) ** 2 + (z / rz) ** 2
            if d > 1.0:
                continue
            m.put(x, 0, z, cols)
            if d > 0.72:
                m.put(x, 1, z, cols)
                if d > 0.86:
                    m.put(x, 2, z, cols)
            elif salt and m.r.random() < 0.5:
                m.put(x, 1, z, SALT)
    return m.boxes()


def items():
    return {
        "driftwood": driftwood(40),
        "shell_fishhook": shell_hook(),
        "shell_hook_line": hook_line(),
        "shell_bead": beads(),
        "shell_bead_string": bead_string(),
        "unfired_salt_pan": salt_pan(CLAY_RAW),
        "salt_pan": salt_pan(CLAY_FIRED),
    }


def boxes_to_cells(boxes):
    v = round(boxes[0][3] - boxes[0][0], 4)
    xs = [b[0] for b in boxes]; zs = [b[2] for b in boxes]
    mx, mz = min(xs), min(zs)
    c = [[round((b[0] - mx) / v), round(b[1] / v), round((b[2] - mz) / v)] + list(b[6:9]) for b in boxes]
    return {"v": v, "o": [0.0, 0.0, 0.0], "c": c}


def main():
    it = items()
    more = {"_about": "Box models of the coast's beachcombing and salt items lying on the ground (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/coast_art.py; regenerate, don't hand-edit."}
    more.update(it)
    with open(OUT, "w") as f:
        f.write("{\n")
        keys = list(more)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(more[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    icons = []
    for k, bx in it.items():
        img = voxel_icons.render(boxes_to_cells(bx), lay=False, pitch=math.radians(38))
        img.save(ITEMS + k + ".png")
        icons.append((k, img))
    if len(sys.argv) > 1:
        s = Image.new("RGBA", (256 * len(icons), 256), (70, 74, 90, 255))
        for i, (k, im) in enumerate(icons):
            s.alpha_composite(im.resize((256, 256), Image.NEAREST), (i * 256, 0))
        s.convert("RGB").save(sys.argv[1])
    print("coast art written:", ", ".join(it))


if __name__ == "__main__":
    main()
