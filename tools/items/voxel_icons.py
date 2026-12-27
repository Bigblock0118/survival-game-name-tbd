"""Render voxel cell models to 64 px item icons in the look of the existing voxel icons
(three-quarter view from above, faces lit top > left > right, a soft dark halo).
Made for the pack tool icons (Kyle, 2026-12-19); run from the repository root."""
import json, math, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

def cells_of(d):
    v = d['v']; o = d['o']
    return [((c[0], c[1], c[2]), (c[3], c[4], c[5])) for c in d['c']], v, o

FACES = {  # normal -> 4 corner offsets
    (1,0,0): [(1,0,0),(1,1,0),(1,1,1),(1,0,1)], (-1,0,0): [(0,0,0),(0,0,1),(0,1,1),(0,1,0)],
    (0,1,0): [(0,1,0),(0,1,1),(1,1,1),(1,1,0)], (0,-1,0): [(0,0,0),(1,0,0),(1,0,1),(0,0,1)],
    (0,0,1): [(0,0,1),(1,0,1),(1,1,1),(0,1,1)], (0,0,-1): [(0,0,0),(0,1,0),(1,1,0),(1,0,0)],
}

def rot(yaw, pitch, lay=True, spin=0.0):
    # lay flat: model y -> world z (rotate about x by +90), as EntityViews does
    def rx(a): c,s=math.cos(a),math.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
    def ry(a): c,s=math.cos(a),math.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
    L = rx(math.pi/2) if lay else np.eye(3)
    return rx(pitch) @ ry(yaw) @ ry(spin) @ L

def render(d, size=64, ss=4, yaw=math.radians(45), pitch=math.radians(30), lay=True, spin=0.0,
           light=(0.62, 1.0, 0.82), margin=0.1, shadow=0.55, span_m=None):
    cells, v, o = cells_of(d)
    filled = {p for p, _ in cells}
    R = rot(yaw, pitch, lay, spin)
    # light per world-space normal: top bright, sides darker; computed after rotation
    polys = []
    for p, col in cells:
        for n, cs in FACES.items():
            if (p[0]+n[0], p[1]+n[1], p[2]+n[2]) in filled: continue
            wn = R @ np.array(n, float)
            if wn[2] <= 1e-6 and True:  # camera looks down -z? we use +z toward viewer
                pass
            pts = np.array([[p[0]+c[0], p[1]+c[1], p[2]+c[2]] for c in cs], float) * v + np.array(o)
            wp = (R @ pts.T).T
            polys.append((wp, wn, col))
    # camera looks along -z (viewer at +z)
    polys = [q for q in polys if q[1][2] > 1e-6]
    allp = np.concatenate([q[0] for q in polys])
    mn = allp[:, :2].min(0); mx = allp[:, :2].max(0)
    S = size * ss
    span = max(mx - mn) / (1 - 2 * margin) if span_m is None else span_m   # span_m: one fixed scale for a sheet
    c = (mn + mx) / 2
    def to_px(w):
        x = (w[:, 0] - c[0]) / span * S + S / 2
        y = -(w[:, 1] - c[1]) / span * S + S / 2
        return list(zip(x, y))
    polys.sort(key=lambda q: q[0][:, 2].mean())
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0)); dr = ImageDraw.Draw(img)
    for wp, wn, col in polys:
        # shade by which way the face points after rotation: up (y) brightest
        up = wn[1]; side = wn[0]
        if up > 0.5: k = light[1]
        elif side < 0: k = light[2]
        else: k = light[0] if side > 0.5 else (light[0]+light[2])/2
        if up < -0.5: k = 0.5
        rgb = tuple(int(min(255, ch * k)) for ch in col)
        dr.polygon(to_px(wp), fill=rgb + (255,))
    small = img.resize((size, size), Image.LANCZOS)
    # soft dark halo like the existing icons
    a = small.getchannel('A')
    halo = a.filter(ImageFilter.GaussianBlur(1.6)).point(lambda x: int(x * shadow))
    base = Image.new('RGBA', (size, size), (20, 16, 12, 0)); base.putalpha(halo)
    out = Image.alpha_composite(base, small)
    return out


# The primitive tool pack's 32 tools: their models were rebuilt as voxel cells
# (question 580) but their icons were still renders of the smooth pack models.
PACK_TOOLS = ["antler_hammer", "arrow", "bone_awl", "bone_needle", "bow", "bow_drill", "chert_flake", "club", "dart",
    "digging_stick_basic", "digging_stick_improvised", "digging_stick_refined", "fire_drill", "grass_brush",
    "hafted_stone_axe", "hammerstone", "harpoon", "leister", "mussel_shell", "pressure_flaker", "pyrite", "scraper",
    "spear_thrower", "stone_hand_axe", "stone_knife", "stone_tipped_spear", "throwing_stick", "tongs", "tusk_scraper",
    "wooden_mallet", "wooden_spade", "wooden_spear"]
## Shown the other side up: the mussel shell's ridged outside reads better than its pale inside.
FLIP = {"mussel_shell"}


def flipped(d):
    zmax = max(c[2] for c in d["c"])
    out = dict(d)
    out["c"] = [[c[0], c[1], zmax - c[2]] + list(c[3:]) for c in d["c"]]
    return out


def main():
    """Run from the repository root: renders each pack tool's icon from its
    voxel cells (assets/models/voxelized.json) into the icon file
    data/textures.json names for it, laid flat like on the ground."""
    tex = json.load(open("data/textures.json"))
    cells = json.load(open("assets/models/voxelized.json"))
    for k in PACK_TOOLS:
        d = flipped(cells[k]) if k in FLIP else cells[k]
        name = tex["items"][k]
        render(d).save("assets/textures/items/%s.png" % name)
        print("icon", k, "->", name)


if __name__ == "__main__":
    main()
