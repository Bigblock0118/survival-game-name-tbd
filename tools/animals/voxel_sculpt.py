"""Sculpting small-voxel animals: a grid of cells, shapes that fill it, a mesher.

An animal is a `Sculpt`: one grid of cubes `v` metres across, y up, the head
toward +z, x to the sides (a cell is centred on x = 0, so a fin one cell thick
sits on the middle line). Shapes are filled into named parts ("Body", "Tail",
"Head", "LegF0"...), each turned about its own pivot by the game's AnimalRig;
parts may overlap, so a joint stays closed when it bends. Colours are sRGB
(0 to 1), as they should look.

`Sculpt.export()` gives each part as rectangles of one colour (touching faces
of one colour joined), and "Far": the whole animal in cells twice as big.
"""
import numpy as np


def _hash(ix, iy, iz, seed):
    h = (ix * 374761393 + iy * 668265263 + iz * 1274126177 + seed * 974634777) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1103515245) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def curve(knots, z):
    """Smooth monotone curve through rows (z, a, b, ...): one array per column."""
    k = np.array(sorted(knots), float)
    zs = k[:, 0]
    i = np.clip(np.searchsorted(zs, z) - 1, 0, len(zs) - 2)
    d = np.diff(zs)
    t = np.clip((z - zs[i]) / d[i], 0.0, 1.0)
    out = []
    for c in range(1, k.shape[1]):
        y = k[:, c]
        s = np.diff(y) / d
        m = np.concatenate([[s[0]], np.where(s[:-1] * s[1:] > 0, 2 * s[:-1] * s[1:] / np.where(s[:-1] + s[1:] == 0, 1, s[:-1] + s[1:]), 0), [s[-1]]])
        t2, t3 = t * t, t * t * t
        out.append((2 * t3 - 3 * t2 + 1) * y[i] + (t3 - 2 * t2 + t) * d[i] * m[i] + (3 * t2 - 2 * t3) * y[i + 1] + (t3 - t2) * d[i] * m[i + 1])
    return out


def rgb(*c):
    return tuple(float(x) for x in c)


class Sculpt:
    def __init__(self, name, v, lo, hi, seed=1):
        self.name, self.v, self.seed = name, v, seed
        self.i0 = np.floor(np.array(lo) / v).astype(int) - 1
        n = np.ceil(np.array(hi) / v).astype(int) + 2 - self.i0
        self.shape = tuple(n)
        self.I = np.indices(self.shape)
        for a in range(3):
            self.I[a] += self.i0[a]
        self.X, self.Y, self.Z = (self.I[a] * v for a in range(3))
        self.colours, self.index = [], {}
        self.parts, self.pivots = {}, {}
        self.part("Body", (0, 0, 0))

    # --- parts and colours ---
    def part(self, name, pivot):
        self.parts[name] = np.zeros(self.shape, np.uint8)
        self.pivots[name] = tuple(float(p) for p in pivot)
        return name

    def col(self, c):
        c = tuple(round(min(1.0, max(0.0, float(x))), 3) for x in c)
        if c not in self.index:
            self.colours.append(c)
            self.index[c] = len(self.colours)
            assert len(self.colours) < 255, "too many colours"
        return self.index[c]

    def fill(self, mask, colour, part="Body"):
        """Fill the cells of mask: one colour, or an index array from `mix`."""
        g = self.parts[part]
        if isinstance(colour, np.ndarray):
            g[mask] = colour[mask]
        else:
            g[mask] = self.col(colour)
        return mask

    def paint(self, mask, colour, parts=("Body",)):
        """Recolour cells of mask that are already filled."""
        for p in ([parts] if isinstance(parts, str) else parts):
            self.fill(mask & (self.parts[p] > 0), colour, p)

    def carve(self, mask, part="Body"):
        self.parts[part][mask] = 0

    def mix(self, value, stops):
        """Index array: the colour of the first stop (limit, colour) above value."""
        out = np.full(self.shape, self.col(stops[-1][1]), np.uint8)
        for limit, c in reversed(stops[:-1]):
            out[value < limit] = self.col(c)
        return out

    # --- noise ---
    def grain(self, seed=0):
        """White noise, one value per cell (0 to 1)."""
        return _hash(self.I[0], self.I[1], self.I[2], self.seed * 31 + seed)

    def blotch(self, size, seed=0, stretch=(1, 1, 1)):
        """Smooth noise (0 to 1, middling near 0.5) with blotches `size` m across."""
        p = [self.I[a] * self.v / (size * stretch[a]) for a in range(3)]
        b = [np.floor(q).astype(int) for q in p]
        f = [q - w for q, w in zip(p, b)]
        f = [t * t * (3 - 2 * t) for t in f]
        out = 0.0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    w = (f[0] if dx else 1 - f[0]) * (f[1] if dy else 1 - f[1]) * (f[2] if dz else 1 - f[2])
                    out = out + w * _hash(b[0] + dx, b[1] + dy, b[2] + dz, self.seed * 17 + seed)
        return out

    # --- shapes (each gives a mask) ---
    def loft(self, knots, power=2.0, shrink=1.0, z0=None, z1=None):
        """A body along z from rows (z, half width, top, bottom), smoothly
        joined. Also returns how high each cell sits in it (-1 belly, 1 back)."""
        w, t, b = curve(knots, self.Z)
        cy, h = (t + b) / 2, np.maximum((t - b) / 2, 1e-6)
        up = (self.Y - cy) / h
        lo = min(k[0] for k in knots) if z0 is None else z0
        hi = max(k[0] for k in knots) if z1 is None else z1
        q = np.abs(self.X / np.maximum(w, 1e-6)) ** power + np.abs(up) ** power
        return (q <= shrink ** power) & (self.Z >= lo - 1e-9) & (self.Z <= hi + 1e-9), up

    def ball(self, c, r, rot=None):
        p = np.stack([self.X - c[0], self.Y - c[1], self.Z - c[2]])
        if rot is not None:
            p = np.tensordot(np.array(rot).T, p, 1)
        return sum((p[a] / r[a]) ** 2 for a in range(3)) <= 1.0

    def tube(self, pts, radii, flat=1.0):
        """A tapering tube along points; flat < 1 squashes it in height."""
        out = np.zeros(self.shape, bool)
        P = np.stack([self.X, self.Y / flat, self.Z])
        for (a, b), (ra, rb) in zip(zip(pts[:-1], pts[1:]), zip(radii[:-1], radii[1:])):
            a, b = (np.array([q[0], q[1] / flat, q[2]], float) for q in (a, b))
            d = b - a
            t = np.clip(np.tensordot(d, P - a[:, None, None, None], 1) / max(d @ d, 1e-12), 0, 1)
            dist2 = ((P - (a[:, None, None, None] + d[:, None, None, None] * t)) ** 2).sum(0)
            out |= dist2 <= np.maximum(ra + (rb - ra) * t, self.v * 0.72) ** 2
        return out

    def plate(self, o, u, w, poly, thick=None):
        """A flat fin: the polygon (points along the directions u and w from
        o), `thick` metres through. Returns the mask and each cell's (u, w)."""
        o, u, w = (np.array(a, float) for a in (o, u, w))
        u = u / np.linalg.norm(u)
        w = w - u * (w @ u)
        w = w / np.linalg.norm(w)
        n = np.cross(u, w)
        P = np.stack([self.X - o[0], self.Y - o[1], self.Z - o[2]])
        pu, pw, pn = (np.tensordot(a, P, 1) for a in (u, w, n))
        inside = np.zeros(self.shape, bool)
        q = list(poly)
        for (u0, w0), (u1, w1) in zip(q, q[1:] + q[:1]):
            if w0 == w1:
                continue
            inside ^= ((w0 > pw) != (w1 > pw)) & (pu < (u1 - u0) * (pw - w0) / (w1 - w0) + u0)
        # One cell thick measured along the grid, however the fin leans.
        half = (thick if thick else self.v) * 0.5 * np.abs(n).max()
        return inside & (pn >= -half - 1e-9) & (pn < half - 1e-9), pu, pw

    def fin(self, poly):
        """An upright fin on the middle line, points as (z, y)."""
        return self.plate((0, 0, 0), (0, 0, 1), (0, 1, 0), poly)

    # --- export ---
    def export(self):
        out = {"v": self.v, "parts": {}}
        whole = np.zeros(self.shape, np.uint8)
        for name, g in self.parts.items():
            whole = np.where(whole > 0, whole, g)
            out["parts"][name] = {"at": self.pivots[name], "quads": quads(g, self.i0)}
        far, i0 = halve(whole, self.i0)
        out["far"] = quads(far, i0)
        out["colours"] = self.colours
        return out


def halve(g, i0):
    """The grid in cells twice as big, each the commonest colour in it."""
    pad = [(int(a) % 2, 0) for a in i0]
    g = np.pad(g, pad)
    g = np.pad(g, [(0, s % 2) for s in g.shape])
    b = g.reshape(g.shape[0] // 2, 2, g.shape[1] // 2, 2, g.shape[2] // 2, 2).transpose(0, 2, 4, 1, 3, 5).reshape(-1, 8)
    out = np.zeros(len(b), np.uint8)
    for r in np.nonzero((b > 0).sum(1) >= 2)[0]:
        c = np.bincount(b[r][b[r] > 0])
        out[r] = c.argmax()
    return out.reshape([s // 2 for s in g.shape]), (np.array(i0) - [p[0] for p in pad]) // 2


def quads(g, i0):
    """Visible faces as rows [axis, side, plane, u0, w0, u1, w1, colour] in
    cells, neighbours of one colour joined into rectangles."""
    rows = []
    p = np.pad(g, 1)
    for axis in range(3):
        for side in (-1, 1):
            n = np.roll(p, -side, axis)
            face = np.where((p > 0) & (n == 0), p, 0)[1:-1, 1:-1, 1:-1]
            face = np.moveaxis(face, axis, 0)
            ua, wa = [a for a in range(3) if a != axis]
            for s in np.nonzero(face.any(axis=(1, 2)))[0]:
                f = face[s].copy()
                for a, b in zip(*np.nonzero(f)):
                    c = f[a, b]
                    if c == 0:
                        continue
                    b1 = b + 1
                    while b1 < f.shape[1] and f[a, b1] == c:
                        b1 += 1
                    a1 = a + 1
                    while a1 < f.shape[0] and (f[a1, b:b1] == c).all():
                        a1 += 1
                    f[a:a1, b:b1] = 0
                    rows.append([axis, side, int(s + i0[axis] + (side > 0)), int(a + i0[ua]), int(b + i0[wa]), int(a1 + i0[ua]), int(b1 + i0[wa]), int(c)])
    return rows
