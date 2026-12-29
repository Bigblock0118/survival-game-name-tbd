"""Voxel models of peas, lentils and farm flax (Block, 2026-12-28), in the style
of tools/plants/plants_voxel.py, one per growth stage and look
(plant.<species>_<stage>_<n>):

  wild_pea     low sprawling stems, small rounded leaflets in pairs, curling
               tendrils; purple flowers; thin dark pods
  pea          the field pea: taller and fuller, white flowers; plump tan pods
  wild_lentil  thin upright sprigs of fine feathery leaflets; tiny pale
               flowers; small flat brown pods
  lentil       a denser, rounder little bush thick with flat golden pods
  flax         farm flax: taller, straighter and thicker than wild flax,
               branching only at the top; big seed bolls

Writes assets/models/voxel_plants_pulses.json (the voxel_plants.json format),
kept beside that file so this feature doesn't rewrite it.

Run from the repository root: python3 tools/plants/pulse_models.py
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from plants_voxel import Grid, dirv, ring, FLAX_DEAD  # noqa: E402

OUT = "assets/models/voxel_plants_pulses.json"

PEA_WILD_LEAF = [(118, 164, 104), (132, 178, 116), (108, 152, 96)]
PEA_WILD_STEM = [(136, 166, 92), (124, 154, 84)]
PEA_WILD_FLOWER = [(226, 116, 214), (204, 96, 196), (244, 150, 228)]
PEA_WILD_POD = [(150, 100, 58), (132, 86, 50), (168, 116, 68)]
PEA_LEAF = [(142, 196, 108), (156, 210, 118), (130, 182, 100)]
PEA_STEM = [(160, 196, 108), (146, 182, 100)]
PEA_FLOWER = [(244, 242, 234), (232, 230, 218)]
PEA_POD = [(240, 214, 118), (226, 198, 104), (248, 228, 138)]

LEN_WILD_LEAF = [(148, 180, 118), (160, 192, 128), (136, 168, 110)]
LEN_WILD_STEM = [(156, 168, 104), (142, 154, 96)]
LEN_WILD_POD = [(176, 116, 64), (156, 100, 56)]
LEN_LEAF = [(164, 200, 118), (178, 214, 130), (152, 188, 108)]
LEN_STEM = [(178, 196, 112), (164, 182, 104)]
LEN_POD = [(236, 180, 88), (222, 164, 76), (246, 196, 108)]
LEN_FLOWER = [(196, 204, 236), (220, 226, 244)]

# Ripe peas and lentils dry off to straw, so a ready plot reads at a distance.
PEA_WILD_RIPE = [(168, 150, 90), (152, 136, 80), (134, 146, 82)]
PEA_RIPE = [(196, 186, 100), (176, 172, 92), (156, 178, 98)]
LEN_WILD_RIPE = [(176, 154, 92), (160, 140, 84), (146, 152, 90)]
LEN_RIPE = [(212, 188, 102), (194, 174, 96), (172, 184, 104)]

FLAX_STEM = [(112, 150, 92), (104, 140, 86), (122, 160, 98)]
FLAX_LEAF = [(98, 142, 104), (108, 154, 112)]
FLAX_FLOWER = [(84, 128, 232), (70, 112, 220), (108, 148, 240)]
FLAX_BOLL = [(190, 160, 82), (176, 146, 72), (204, 174, 96)]


def pea(wild, stage, var):
    g = Grid(0.015, (1500 if wild else 1600) + var)
    leaf, stem = (PEA_WILD_LEAF, PEA_WILD_STEM) if wild else (PEA_LEAF, PEA_STEM)
    if stage == "ripe":
        leaf = stem = PEA_WILD_RIPE if wild else PEA_RIPE
    young = stage == "young"
    height = (0.5 if wild else 0.68) * (0.35 if young else 1.0)
    stems = 3 if young else (4 if wild else 5)
    for a in ring(g, stems, 1.0):
        r0 = g.r.uniform(0.02, 0.07)
        prev = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = height * g.r.uniform(0.75, 1.05)
        segs = 2 if young else 4
        for s in range(segs):
            # a wild pea wanders and leans; the field pea stands straighter
            bend = a + g.r.uniform(-1.3, 1.3)
            out = (0.07 if wild else 0.035) * g.r.uniform(0.4, 1.0)
            nxt = (prev[0] + math.cos(bend) * out, prev[1] + h / segs, prev[2] + math.sin(bend) * out)
            g.line(prev, nxt, stem)
            for side in (-1, 1):
                ya = bend + side * 1.5 + g.r.uniform(-0.3, 0.3)
                g.blade(nxt, dirv(ya, math.radians(18)), 0.05 if wild else 0.065, 0.032 if wild else 0.044, 0.008, leaf, shape="oval", flat=True)
            # a tendril curling up and away
            if s % 2 == 1:
                tip = (nxt[0] + math.cos(bend) * 0.045, nxt[1] + 0.035, nxt[2] + math.sin(bend) * 0.045)
                g.line(nxt, tip, stem, keep=True)
                g.put(tip[0] + math.cos(bend + 1.4) * g.v, tip[1], tip[2] + math.sin(bend + 1.4) * g.v, g.pick(stem))
            if s >= 1 and stage == "mature":
                fy = bend + 2.6
                c = (nxt[0] + math.cos(fy) * 0.03, nxt[1] + 0.02, nxt[2] + math.sin(fy) * 0.03)
                cols = PEA_WILD_FLOWER if wild else PEA_FLOWER
                for dx, dy, dz in ((0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1)):
                    g.put(c[0] + dx * g.v, c[1] + dy * g.v, c[2] + dz * g.v, g.pick(cols))
            if s >= 1 and stage == "ripe":
                for side in (0, 1):
                    py = bend + 2.4 + side * 2.0 + g.r.uniform(-0.3, 0.3)
                    top = (nxt[0] + math.cos(py) * 0.025, nxt[1], nxt[2] + math.sin(py) * 0.025)
                    end = (top[0] + math.cos(py) * 0.02, top[1] - (0.06 if wild else 0.08), top[2] + math.sin(py) * 0.02)
                    g.line(top, end, PEA_WILD_POD if wild else PEA_POD, w=0.02)
            prev = nxt
    return g


def lentil(wild, stage, var):
    g = Grid(0.012, (1700 if wild else 1800) + var)
    leaf, stem = (LEN_WILD_LEAF, LEN_WILD_STEM) if wild else (LEN_LEAF, LEN_STEM)
    if stage == "ripe":
        leaf = stem = LEN_WILD_RIPE if wild else LEN_RIPE
    young = stage == "young"
    height = (0.34 if wild else 0.44) * (0.4 if young else 1.0)
    stems = 5 if young else (8 if wild else 12)
    for a in ring(g, stems, 1.0):
        r0 = g.r.uniform(0.0, 0.06)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = height * g.r.uniform(0.7, 1.05)
        lean = dirv(a, math.radians(g.r.uniform(66, 84)))
        top = (base[0] + lean[0] * h, h, base[2] + lean[2] * h)
        g.line(base, top, stem)
        # fine leaflets in pairs up the sprig
        n = max(2, int(h / 0.035))
        for k in range(n):
            t = 0.2 + 0.8 * k / n
            node = (base[0] + (top[0] - base[0]) * t, h * t, base[2] + (top[2] - base[2]) * t)
            for side in (-1, 1):
                ya = a + side * 1.6
                g.put(node[0] + math.cos(ya) * g.v, node[1], node[2] + math.sin(ya) * g.v, g.pick(leaf))
                g.put(node[0] + math.cos(ya) * g.v * 2, node[1] + g.v, node[2] + math.sin(ya) * g.v * 2, g.pick(leaf))
            if stage == "mature" and k > n // 2 and g.r.random() < 0.3:
                g.put(node[0] + math.cos(a) * g.v * 2, node[1] + g.v, node[2] + math.sin(a) * g.v * 2, g.pick(LEN_FLOWER))
            if stage == "ripe" and k > n // 3 and g.r.random() < (0.4 if wild else 0.7):
                ya = a + g.r.uniform(-2.0, 2.0)
                pod = LEN_WILD_POD if wild else LEN_POD
                p = (node[0] + math.cos(ya) * g.v * 2, node[1], node[2] + math.sin(ya) * g.v * 2)
                col = g.pick(pod)
                g.put(p[0], p[1], p[2], col)
                g.put(p[0] + g.v, p[1], p[2], col)
                g.put(p[0], p[1] - g.v, p[2], col)
                if not wild:
                    g.put(p[0] + g.v, p[1] - g.v, p[2], g.pick(pod))
    return g


def flax(stage, var):
    g = Grid(0.015, 1900 + var)
    grow = {"young": 0.4, "mature": 0.95, "flowering": 1.0, "seeding": 1.0, "dormant": 0.95}[stage]
    dead = stage == "dormant"
    stems = 7 if stage == "young" else 14
    for a in ring(g, stems, 1.0):
        r0 = g.r.uniform(0.0, 0.09)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        h = 0.86 * grow * g.r.uniform(0.9, 1.02)
        lean = dirv(a, math.radians(g.r.uniform(85, 89)))   # drilled stems stand straight
        top = (base[0] + lean[0] * h, h, base[2] + lean[2] * h)
        g.line(base, top, FLAX_DEAD if dead else FLAX_STEM)
        for k in range(int(h / 0.08)):
            t = 0.15 + 0.6 * k / max(1, int(h / 0.08))
            node = (base[0] + (top[0] - base[0]) * t, h * t, base[2] + (top[2] - base[2]) * t)
            if not dead or g.r.random() < 0.25:
                g.line(node, (node[0] + math.cos(a + k * 2.1) * 0.022, node[1] + 0.022, node[2] + math.sin(a + k * 2.1) * 0.022),
                       FLAX_DEAD if dead else FLAX_LEAF)
        if stage in ("young", "mature"):
            continue
        for b in range(g.r.randint(2, 3)):
            ya = a + b * 2.2 + g.r.uniform(-0.4, 0.4)
            tip = (top[0] + math.cos(ya) * 0.035, top[1] + g.r.uniform(0.02, 0.05), top[2] + math.sin(ya) * 0.035)
            g.line(top, tip, FLAX_DEAD if dead else FLAX_STEM)
            if stage == "flowering":
                for dx, dz in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                    g.put(tip[0] + dx * g.v, tip[1] + g.v, tip[2] + dz * g.v, g.pick(FLAX_FLOWER))
            else:
                g.ball((tip[0], tip[1] + g.v, tip[2]), 0.019, FLAX_DEAD if dead else FLAX_BOLL)
    return g


SPECIES = {
    "wild_pea": (lambda st, v: pea(True, st, v), ["young", "mature", "ripe"]),
    "pea": (lambda st, v: pea(False, st, v), ["young", "mature", "ripe"]),
    "wild_lentil": (lambda st, v: lentil(True, st, v), ["young", "mature", "ripe"]),
    "lentil": (lambda st, v: lentil(False, st, v), ["young", "mature", "ripe"]),
    "flax": (flax, ["young", "mature", "flowering", "seeding", "dormant"]),
}


def main():
    out = {"_about": "Voxel models of peas, lentils and farm flax. Made by tools/plants/pulse_models.py; do not edit by hand."}
    for sp, (fn, stages) in SPECIES.items():
        for st in stages:
            for var in (1, 2):
                out["plant.%s_%s_%d" % (sp, st, var)] = fn(st, var).entry()
    with open(OUT, "w") as f:
        f.write("{\n")
        keys = list(out.keys())
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(out[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")
    print("wrote %s: %d models" % (OUT, len(out) - 1))


if __name__ == "__main__":
    main()
