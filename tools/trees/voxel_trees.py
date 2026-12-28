#!/usr/bin/env python3
"""Step 2 of the voxel trees (Kyle, 2026-12-28; docs/design/voxel-trees.md):
cuts the shapes dump_tree_shapes.gd wrote into 10 cm cells (the near model)
and 20 cm leaf cells (the lighter one), and joins the cells' outer faces into
as few rectangles as it can.

Each model has three surfaces: the trunk (every wood cell near the trunk's
axis, left as single cells, so TreeGirth can push it out or in without opening
cracks), the branches and the leaves. Wood is meshed as if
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
# The trunk follows the tree's own radius in full up to the first share of its
# height and less and less up to the second, so it narrows evenly (Kyle,
# 2026-12-28: ending it at 0.3 gave thick trunks a bottle's shoulder).
GIRTH = (0.3, 1.0)
SHELL_M = 0.9        # how thick the leaves of a crown are, seen from inside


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


def trunk_line(wood):
    """The trunk's middle in each layer (metres), carried on up where it ends."""
    out = []
    at = None
    for y in range(wood.n[1]):
        c = (np.argwhere(wood.a[:, y, :] > 0) + 0.5) * wood.v + wood.lo[[0, 2]]
        near = c[np.hypot(*(c - (at if at is not None else 0)).T) < 0.45] if len(c) else c
        if len(near):
            at = near.mean(0) if at is None else at * 0.6 + near.mean(0) * 0.4
        out.append(at if at is not None else np.zeros(2))
    first = next(i for i, p in enumerate(out) if np.any(p))
    return np.array([out[max(i, first)] for i in range(len(out))])


def stroke(wood, pts, r0, r1, mark):
    """A limb along a line of points, r0 thick at the start and r1 at the end."""
    pts = np.array(pts)
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        n = int(np.linalg.norm(b - a) / wood.v * 2) + 2
        for f in np.linspace(0, 1, n):
            p = a + (b - a) * f
            r = r0 + (r1 - r0) * (i + f) / (len(pts) - 1)
            ix = np.floor(p / wood.v).astype(int)[None]
            if r > 0.07:
                ix = wood.box(p - r, p + r)
                ix = np.concatenate([ix[np.linalg.norm((ix + 0.5) * wood.v - p, axis=1) < r], np.floor(p / wood.v).astype(int)[None]])
            k = ix - np.round(wood.lo / wood.v).astype(int)
            k = k[np.all((k >= 0) & (k < wood.n), 1)]
            k = k[wood.a[tuple(k.T)] == 0]
            wood.a[tuple(k.T)] = mark


def curve(a, b, rise, bow, n=7):
    """From a to b, setting off `rise` of the way up first, a little crooked."""
    c = a + (b - a) * 0.45 + np.array([0, rise, 0]) + bow
    f = np.linspace(0, 1, n)[:, None]
    return (1 - f) ** 2 * a + 2 * f * (1 - f) * c + f**2 * b


def groups(p, k, rng):
    """p shared out among k middles (k-means), as a list of index arrays."""
    k = min(k, len(p))
    mid = p[rng.choice(len(p), k, replace=False)]
    for _ in range(12):
        own = np.argmin(((p[:, None] - mid[None]) ** 2).sum(-1), 1)
        mid = np.array([p[own == i].mean(0) if (own == i).any() else mid[i] for i in range(k)])
    return [np.flatnonzero(own == i) for i in range(k) if (own == i).any()]


def grow_whorls(wood, leaf, line, h, rng, gap, each, droop, dead):
    """A spruce's or larch's branches: rings of thin ones all the way up, out
    into the needles; the low ones dead, short and bare, from
    above a player's head."""
    x = (np.arange(wood.n[0]) + 0.5) * wood.v + wood.lo[0]
    z = (np.arange(wood.n[2]) + 0.5) * wood.v + wood.lo[2]
    y, turn = 2.0, rng.random() * 6.3
    while y < h * 0.95:
        c = line[int((y - wood.lo[1]) / wood.v)]
        lay = leaf[:, int((y - wood.lo[1]) / wood.v), :]
        d = np.hypot(x[:, None] - c[0], z[None, :] - c[1])
        ang = np.arctan2(z[None, :] - c[1], x[:, None] - c[0])
        n = each + int(rng.integers(0, 2))
        for i in range(n):
            a = turn + (i + rng.uniform(-0.25, 0.25)) * 2 * np.pi / n
            sector = lay & (np.abs(np.angle(np.exp(1j * (ang - a)))) < 0.3)
            reach = np.quantile(d[sector], 0.8) if sector.sum() > 3 else 0.0
            bare = y < h * dead
            if bare and (reach < 0.5 or rng.random() < 0.55):
                reach = rng.uniform(0.45, 1.3)
            elif reach < 0.3:
                continue
            p0 = np.array([c[0], y, c[1]])
            end = p0 + [np.cos(a) * reach, -droop * reach, np.sin(a) * reach]
            stroke(wood, curve(p0, end, 0.08 * reach, rng.normal(0, 0.04 * reach, 3), 5), 0.09 if reach > 2.2 else 0.05, 0.03, 2 if wood.upper else 1)
        y += gap * rng.uniform(0.8, 1.2) * (1.0 if y < h * 0.7 else 0.75)
        turn += 0.9


def grow_limbs(wood, leaf, line, r, rng, big, shoots):
    """A broadleaf's or pine's: a few big limbs that leave the trunk under the
    leaves and fork twice on the way out to them. Returns the ends."""
    cells = np.argwhere(leaf)
    if shoots:     # a linden's shoots round its foot are no part of the crown
        cells = cells[cells[:, 1] * wood.v + wood.lo[1] > 2.2]
    p = (cells[rng.choice(len(cells), min(3000, len(cells)), replace=False)] + 0.5) * wood.v + wood.lo
    low, high = np.quantile(p[:, 1], [0.03, 0.97])
    top = wood.lo[1] + wood.v * np.flatnonzero((wood.a > 0).any((0, 2))).max()
    mark = 2 if wood.upper else 1
    ends = []
    for g in groups(p, big, rng):
        q = p[g]
        m = q.mean(0)
        away = np.hypot(m[0], m[2])
        y = np.clip(m[1] - 0.75 * away - 0.4, low - 0.3, min(top, high) - 0.8)
        c = line[int(np.clip((y - wood.lo[1]) / wood.v, 0, len(line) - 1))]
        root = np.array([c[0], y, c[1]])
        fork = root + (m - root) * 0.55
        r1 = np.clip(r * 0.42, 0.08, 0.17)
        stem = curve(root, fork, 0.1 * away, rng.normal(0, 0.12, 3))
        stroke(wood, stem, r1, r1 * 0.75, mark)
        for g2 in groups(q, 3 if len(q) < 350 else 4, rng):
            m2 = q[g2].mean(0)
            mid = fork + (m2 - fork) * 0.7
            stroke(wood, curve(fork, mid, 0.15, rng.normal(0, 0.12, 3)), r1 * 0.68, 0.06, mark)
            for g3 in groups(q[g2], 4, rng):
                m3 = q[g2][g3].mean(0)
                start = fork + (mid - fork) * rng.uniform(0.55, 1.0)
                stroke(wood, curve(start, m3, 0.1, rng.normal(0, 0.1, 3), 5), 0.05, 0.03, mark)
                ends.append(m3)
    return np.array(ends)


def hollow(wood, leaf, ends):
    """Leaves grow on the outside of a crown, in the light: those further in
    than SHELL_M from its top and sides go, but for some round the twigs' ends.
    What is left stays joined to the tree."""
    crown = leaf | (wood.a > 0)
    under = np.flip(np.maximum.accumulate(np.flip(crown, 1), 1), 1)     # the crown and all below it
    deep = nd.distance_transform_edt(under) * wood.v
    ix = np.argwhere(leaf)
    p = (ix + 0.5) * wood.v + wood.lo
    keep = deep[leaf] < SHELL_M * (0.75 + 0.5 * noise(ix * wood.v, 0.9, 5))
    if len(ends):
        from scipy.spatial import cKDTree
        d, _ = cKDTree(ends).query(p)
        keep |= d < 0.22 + 0.4 * noise(ix * wood.v, 0.35, 9)
    out = np.zeros_like(leaf)
    out[tuple(ix[keep].T)] = True
    out &= nd.convolve(out.astype(np.uint8), np.ones((3, 3, 3), np.uint8), mode="constant") > 7
    lab, _ = nd.label(out | (wood.a > 0), np.ones((3, 3, 3)))
    return out & (lab == np.bincount(lab[wood.a > 0]).argmax())


# How each species branches: rings (gap, a ring's branches, droop, share of the
# height with dead ones) or big limbs. Birch and oak have their model's own.
WHORLS = {"spruce": (0.65, 4, 0.22, 0.2), "larch": (0.65, 4, 0.05, 0.3)}
LIMBS = {"pine": 6, "yew": 6, "elm": 7, "beech": 8, "linden": 8, "ash": 6, "maple": 7, "hornbeam": 6, "crab_apple": 5, "wild_cherry": 6, "alder": 7}


def branch_out(shape, wood, leaf, name):
    """Real branches from the trunk to the leaves (asked for by Kyle,
    2026-12-28, who looked up a bare trunk in a hollow crown)."""
    sp = shape["species"]
    rng = np.random.default_rng(sum(map(ord, name)))
    wood.upper = sp == "pine"
    if sp in WHORLS:
        grow_whorls(wood, leaf, trunk_line(wood), shape["h"], rng, *WHORLS[sp])
    elif sp in LIMBS:
        ends = grow_limbs(wood, leaf, trunk_line(wood), trunk_axis(wood)[1], rng, LIMBS[sp], sp == "linden")
        leaf = hollow(wood, leaf, ends)
    return leaf & (wood.a == 0)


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
    whole = leaf
    leaf = branch_out(shape, wood, leaf, name)
    x = (np.arange(wood.n[0]) + 0.5) * FINE + wood.lo[0] - mid[0]
    z = (np.arange(wood.n[2]) + 0.5) * FINE + wood.lo[2] - mid[1]
    near = np.hypot(x[:, None], z[None, :])[:, None, :] < r * 3.5 + 0.2
    low = np.ones((1, wood.n[1], 1), bool)     # the whole trunk is pushed out, so none of it is joined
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
    # Hollow where the full model is.
    eight = lambda m: m.reshape(big.n[0], 2, big.n[1], 2, big.n[2], 2).sum((1, 3, 5))
    lf2 &= (eight(leaf) * 2 >= eight(whole)) | (eight(whole) == 0) & (nd.maximum_filter(eight(leaf), 3) > 0)
    lf2 = (lf2 | (big.a > 0) & (gl.a > 0)) & (eight(wood.a > 0) < 3)
    surf["leaf_far"] = faces(lf2.astype(int), lf2, gl)
    info = {"species": shape["species"], "h": shape["h"], "axis": [round(float(mid[0]), 4), round(float(mid[1]), 4)], "r": round(r, 4),
            "girth": [round(shape["h"] * GIRTH[0], 2), round(shape["h"] * GIRTH[1], 2)]}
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
