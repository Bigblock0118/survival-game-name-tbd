#!/usr/bin/env python3
"""Step 2 of the voxel trees (Kyle, 2026-12-28; docs/design/voxel-trees.md):
cuts the shapes dump_tree_shapes.gd wrote into 10 cm cells (the near model)
and 20 cm leaf cells (the lighter one), and joins the cells' outer faces into
as few rectangles as it can.

Each model has three surfaces: the trunk (every wood cell near the trunk's
axis; its low part is left as single cells, so TreeGirth can push it out or in
without opening cracks), the branches and the leaves. Wood is meshed as if
there were no leaves, so a tree in winter has no holes. The colours are not in
the mesh: voxel_tree.gdshader gives every cell its own tone.

Run: python3 tools/trees/voxel_trees.py /tmp/vt [name ...]     (numpy, scipy, Pillow)
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
FINE, COARSE = 0.1, 0.2
GIRTH_TOP = 0.3      # the trunk follows the tree's radius up to this share of its height


def hash01(p, seed=0):
    p = p.astype(np.int64)
    h = (p[..., 0] * 374761393 + p[..., 1] * 668265263 + p[..., 2] * 2147483647 + seed * 974711) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise(p, scale, seed):
    q = p / scale
    f = np.floor(q).astype(int)
    t = q - f
    t = t * t * (3 - 2 * t)
    out = 0
    for i in range(8):
        o = np.array([i & 1, i >> 1 & 1, i >> 2 & 1])
        out = out + np.prod(np.where(o, t, 1 - t), -1) * hash01(f + o, seed)
    return out


class Grid:
    """Cells of size v; index 0 lies at whole-metre corner `lo`."""

    def __init__(self, lo, hi, v):
        self.v = v
        self.lo = lo
        self.n = np.round((hi - lo) / v).astype(int)
        self.a = np.zeros(self.n, np.uint8)

    def put(self, cells, mark):
        ix = cells - np.round(self.lo / self.v).astype(int)
        ok = np.all((ix >= 0) & (ix < self.n), 1)
        self.a[tuple(ix[ok].T)] = mark[ok] if isinstance(mark, np.ndarray) else mark

    def box(self, lo, hi):
        a = np.floor(lo / self.v).astype(int)
        b = np.ceil(hi / self.v).astype(int)
        return np.stack(np.meshgrid(*[np.arange(a[i], b[i] + 1) for i in range(3)], indexing="ij"), -1).reshape(-1, 3)


def limb(g, basis, origin, top, mark):
    """A tapered round limb, and its middle line so a thin one stays joined."""
    r = np.linalg.norm(basis[0])
    y = basis[1]
    a = origin - y / 2
    length = np.linalg.norm(y)
    if r < 0.018 or length < 0.01:
        return
    u = y / length
    ix = g.box(np.minimum(a, a + y) - r, np.maximum(a, a + y) + r)
    p = (ix + 0.5) * g.v - a
    t = p @ u
    d = np.linalg.norm(p - t[:, None] * u, axis=1)
    k = (t > -0.02) & (t < length + 0.02) & (d < r * (1 + (top - 1) * np.clip(t / length, 0, 1)))
    f = np.linspace(0, 1, int(length / g.v * 3) + 2)
    f = f[r * (1 + (top - 1) * f) > min(0.022, r * 0.6)]
    for cells in (ix[k], np.floor((a + f[:, None] * y) / g.v).astype(int)):
        g.put(cells, mark(cells) if callable(mark) else mark)


def surface_cells(verts, index, v, step=0.03):
    """Cells a triangle surface passes through, with its area in each."""
    t = verts[index.reshape(-1, 3)]
    e1, e2 = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    area = np.linalg.norm(np.cross(e1, e2), axis=1) / 2
    n = np.maximum(1, np.ceil(area / step**2).astype(int))
    idx = np.repeat(np.arange(len(t)), n)
    rng = np.random.default_rng(3)
    a, b = rng.random(len(idx)), rng.random(len(idx))
    over = a + b > 1
    a[over], b[over] = 1 - a[over], 1 - b[over]
    p = t[idx, 0] + a[:, None] * e1[idx] + b[:, None] * e2[idx]
    cells, inv = np.unique(np.floor(p / v).astype(int), axis=0, return_inverse=True)
    return cells, np.bincount(inv.ravel(), (area / n)[idx])


def cells_of(shape, v, spray):
    """(grid of wood cells: 1 lower bark, 2 upper bark or twig; bool leaf cells)"""
    sp = shape["species"]
    pts = []
    meshes = []
    if "meshes" in shape:
        for file, name in shape["meshes"]:
            meshes.append((np.fromfile(file + ".v", "<f4").reshape(-1, 3).astype(float), np.fromfile(file + ".i", "<i4"), name))
            pts.append(meshes[-1][0])
    else:
        for key, parts in shape["parts"].items():
            for p in parts:
                b, o = np.array(p[:9]).reshape(3, 3), np.array(p[9:12])
                e = np.abs(b).sum(0) * (1.4 if key == "clusters" else 1.0)
                pts.append(np.array([o - e, o + e]))
    pts = np.concatenate(pts)
    lo, hi = np.floor(pts.min(0)) - 1, np.ceil(pts.max(0)) + 1
    lo[1] = -1
    wood, leaf = Grid(lo, hi, v), Grid(lo, hi, v)
    if meshes:
        for verts, index, name in meshes:
            if "petiole" in name:
                continue
            cells, area = surface_cells(verts, index, v)
            if "leaf" in name:
                leaf.put(cells[area > 0.45 * v * v], 1)
            elif "Fine" in name:
                wood.put(cells[area > 1.1 * v * v * v / FINE], 2)
            else:
                wood.put(cells[area > 0.35 * v * v], 2 if "limb" in name else 1)
        for y in range(wood.n[1]):     # the trunk is solid
            layer = wood.a[:, y, :]
            layer[nd.binary_fill_holes(layer > 0) & (layer == 0)] = 1
    else:
        parts = shape["parts"]
        for key, top in (("trunks", 0.9), ("branches", 0.3)):
            for p in parts[key]:
                b, o = np.array(p[:9]).reshape(3, 3), np.array(p[9:12])
                mark = 1
                if sp == "pine":
                    mark = 2
                    if p[12] >= 2:     # TreeModels.blend_bark: the height and half width of the change
                        at, half = p[13] + o[1], p[14]
                        mark = lambda c, at=at, half=half: np.where(c[:, 1] * v + hash01(c) * half * 2 - half > at, 2, 1).astype(np.uint8)
                limb(wood, b, o, top, mark)
        for n, p in enumerate(parts["clusters"]):
            b, o = np.array(p[:9]).reshape(3, 3), np.array(p[9:12])
            size = np.linalg.norm(b, axis=1)
            ix = leaf.box(o - size.max() * 1.4, o + size.max() * 1.4)
            q = (ix + 0.5) * v - o
            d = np.linalg.norm(np.stack([q @ b[i] / size[i] ** 2 for i in range(3)], -1), axis=1)
            w = d / 1.02 + 0.85 * (noise(ix * v, 0.42, n) - 0.5) + 0.12 * (hash01(ix, n) - 0.5)
            leaf.put(ix[w < 0.86], 1)
        for p in parts["cones"]:
            b, o = np.array(p[:9]).reshape(3, 3), np.array(p[9:12])
            r, h = np.linalg.norm(b[0]) * 0.9, np.linalg.norm(b[1])
            a = o - [0, h / 2, 0]
            ix = leaf.box(a - [r, 0, r], a + [r, h, r])
            q = (ix + 0.5) * v - a
            leaf.put(ix[(np.hypot(q[:, 0], q[:, 2]) < r * (1 - q[:, 1] / h)) & (q[:, 1] > 0)], 1)
        for p in parts["sprays"]:
            b, o = np.array(p[:9]).reshape(3, 3), np.array(p[9:12])
            m = int(np.linalg.norm(b[0]) / v * 2) + 2
            s = (np.arange(m) + 0.5) / m
            x, y = [c.ravel() for c in np.meshgrid(s, s)]
            k = spray[(y * spray.shape[0]).astype(int), (x * spray.shape[1]).astype(int)]
            leaf.put(np.floor((o + x[k, None] * b[0] + (0.25 - y[k])[:, None] * b[1]) / v).astype(int), 1)
    lf = leaf.a > 0
    wd = wood.a > 0
    lf &= nd.convolve(lf.astype(np.uint8), np.ones((3, 3, 3), np.uint8), mode="constant") > 4   # no lone leaves
    lf |= nd.binary_fill_holes(lf | wd)          # no hidden faces round closed-in air
    lab, _ = nd.label(lf | wd, np.ones((3, 3, 3)))   # nothing floating off the tree
    keep = lab == np.bincount(lab[wd]).argmax()
    if v == FINE:
        wood.a[~keep] = 0
    lf &= keep & (wood.a == 0)
    return wood, leaf, lf


def rects(m):
    """Rectangles of equal non-zero values covering a 2D array."""
    out = []
    m = m.copy()
    for y in range(m.shape[0]):
        row = m[y]
        for x in np.flatnonzero(row):
            c = row[x]
            if c == 0:
                continue
            x1 = x + 1
            while x1 < len(row) and row[x1] == c:
                x1 += 1
            y1 = y + 1
            while y1 < m.shape[0] and (m[y1, x:x1] == c).all():
                y1 += 1
            m[y:y1, x:x1] = 0
            out.append((y, x, y1, x1, c))
    return out


def faces(cls, solid, g, single=None):
    """Quads (corner points, normal, class) of `cls` cells' faces that aren't
    against a `solid` cell; cells in `single` are not joined."""
    pts, nrm, cl = [], [], []
    for ax in range(3):
        u, w = [j for j in range(3) if j != ax]
        for sg in (1, -1):
            f = np.where(np.roll(solid, -sg, ax), 0, cls)
            for i in np.flatnonzero(f.any(axis=(u, w))):
                layer = np.take(f, i, ax)
                found = []
                if single is not None:
                    alone = np.take(single, i, ax) & (layer > 0)
                    found = [(y, x, y + 1, x + 1, layer[y, x]) for y, x in np.argwhere(alone)]
                    layer = np.where(alone, 0, layer)
                for a0, b0, a1, b1, c in found + rects(layer):
                    q = np.zeros((4, 3))
                    q[:, ax] = i + (sg > 0)
                    q[:, u] = [a0, a1, a1, a0]
                    q[:, w] = [b0, b0, b1, b1]
                    if (sg > 0) == (ax != 1):
                        q = q[::-1]     # Godot's front faces run clockwise
                    n = np.zeros(3)
                    n[ax] = sg
                    pts.append(q * g.v + g.lo)
                    nrm.append(n)
                    cl.append(c)
    return np.array(pts, "<f4").reshape(-1, 4, 3), np.array(nrm, "<f4").reshape(-1, 3), np.array(cl, "<i4")


def trunk_axis(wood):
    """The trunk's middle and radius between 0.6 and 2 m up."""
    y0, y1 = [int(round((y - wood.lo[1]) / wood.v)) for y in (0.6, 2.0)]
    c = np.argwhere(wood.a[:, y0:y1, :] > 0)[:, [0, 2]]
    p = (c + 0.5) * wood.v + wood.lo[[0, 2]]
    p = p[np.linalg.norm(p, axis=1) < 1.0]
    return p.mean(0), float(np.sqrt(len(p) / (y1 - y0) * wood.v**2 / np.pi))


def build(name, shape, spray, out):
    wood, _, leaf = cells_of(shape, FINE, spray)
    mid, r = trunk_axis(wood)
    x = (np.arange(wood.n[0]) + 0.5) * FINE + wood.lo[0] - mid[0]
    z = (np.arange(wood.n[2]) + 0.5) * FINE + wood.lo[2] - mid[1]
    near = np.hypot(x[:, None], z[None, :])[:, None, :] < r * 3.5 + 0.2
    top = shape["h"] * GIRTH_TOP
    low = ((np.arange(wood.n[1])) * FINE + wood.lo[1] < top + 0.2)[None, :, None]
    solid = wood.a > 0
    # The trunk surface: near the axis and joined to the foot.
    lab, _ = nd.label(solid & near)
    foot = np.bincount(lab[:, : int(round((0.5 - wood.lo[1]) / FINE)), :].ravel())
    foot[0] = 0
    is_trunk = lab == foot.argmax()
    surf = {}
    surf["trunk"] = faces(np.where(is_trunk, wood.a, 0).astype(int), solid, wood, np.broadcast_to(low, solid.shape))
    surf["branch"] = faces(np.where(is_trunk, 0, wood.a).astype(int), solid, wood, near & low)
    surf["leaf"] = faces(leaf.astype(int), solid | leaf, wood)
    big, gl, lf2 = cells_of(shape, COARSE, spray)
    # Coarse leaf cells give way where the 10 cm wood shows.
    lf2 = (lf2 | (big.a > 0) & (gl.a > 0)) & ((wood.a > 0).reshape(big.n[0], 2, big.n[1], 2, big.n[2], 2).sum((1, 3, 5)) < 3)
    surf["leaf_far"] = faces(lf2.astype(int), lf2, gl)
    info = {"species": shape["species"], "h": shape["h"], "axis": [round(float(mid[0]), 4), round(float(mid[1]), 4)], "r": round(r, 4),
            "girth": [round(top * 0.6, 2), round(top, 2)]}
    for key, (p, n, c) in surf.items():
        p.tofile(f"{out}/{name}.{key}.p")
        n.tofile(f"{out}/{name}.{key}.n")
        c.tofile(f"{out}/{name}.{key}.c")
        info[key] = len(p)
    json.dump(info, open(f"{out}/{name}.json", "w"))
    t = {k: info[k] * 2 for k in surf}
    print("%-14s r %.2f  trunk %6d branch %6d leaf %7d | far leaf %6d" % (name, r, *t.values()), flush=True)


if __name__ == "__main__":
    out = sys.argv[1]
    shapes = json.load(open(out + "/shapes.json"))
    spray = np.array(Image.open(ROOT + "/assets/textures/entities/spray_spruce.png").convert("RGBA"))[..., 3] > 110
    for name in sys.argv[2:] or shapes:
        build(name, shapes[name], spray, out)
