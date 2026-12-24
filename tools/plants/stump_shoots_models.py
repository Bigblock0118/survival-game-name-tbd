"""Voxel models for the shoots a felled tree's stump sends up (Block, question
3532: "after a few game seasons the stump sends up shoots that can be cut
again, as coppice").

The shoots stand on the stump's cut top: the model's base (y = 0) is the top
of the stump, centred on it, and the shoots spring from round its rim (a
stump is 0.2 to 0.45 m across the radius, so they come up from 0.17 to
0.3 m out), leaning out a little, the way coppice regrowth fans out from a
stool. Each tree keeps its own look so it can be told apart from the hazel
and willow thickets and from each other:
  oak    stout grey-brown shoots, clusters of lobed dark green leaves; the
         first sprouts flush bronze-red; in winter young oak keeps some of
         its dead brown leaves
  birch  slender red-brown wands, small bright green leaves; purple-brown
         twigs in winter
  elm    zigzag shoots, big rough oval leaves in flat sprays; bare in winter
  yew    green shoots thick with flat, very dark needles; evergreen, so it
         has no winter stage

Stages follow data/plants.json "<tree>_shoots": sprouts (just come up),
young, mature (ready to cut), dormant (winter, leaves gone). Colours are
picked about 1.3 times brighter than wanted, since the world dims voxel
models by VoxelItems.SEEN (0.66).

plants_voxel.py builds these with the other plants (plants_voxel.build(
["oak_shoots", "birch_shoots", "elm_shoots", "yew_shoots"])); their entries
were added to assets/models/voxel_plants.json beside the others, since the
sea plants there come from another tool and a whole rebuild would drop them.
Then tools/plants/far_sprites.py oak_shoots,birch_shoots,elm_shoots,yew_shoots
draws their far sprites.
"""
import math

from plants_voxel import Grid, dirv, ring

V = 0.04
RIM = (0.17, 0.3)   # how far out from the stump's middle the shoots spring

LOOKS = {
    "oak": {
        "seed": 5100, "n": 9, "h": 1.9, "lean": (62, 76), "bend": 0.1,
        "stem": [(136, 116, 92), (124, 106, 84), (146, 124, 98)],
        "leaf": [(84, 128, 52), (76, 118, 46), (92, 138, 58)],
        "flush": [(176, 104, 66), (164, 94, 58), (186, 118, 72)],
        "dead": [(168, 120, 70), (154, 108, 62)],
        "twig": [(128, 110, 90), (118, 100, 82)],
        "kind": "lobed",
    },
    "birch": {
        "seed": 5200, "n": 11, "h": 2.0, "lean": (66, 80), "bend": 0.16,
        "stem": [(150, 92, 72), (138, 84, 66), (160, 102, 80)],
        "leaf": [(128, 178, 74), (140, 188, 82), (118, 166, 66)],
        "flush": [(144, 196, 90), (132, 184, 80)],
        "dead": [],
        "twig": [(132, 86, 92), (120, 78, 84), (144, 96, 100)],
        "kind": "small",
    },
    "elm": {
        "seed": 5300, "n": 8, "h": 1.8, "lean": (58, 72), "bend": 0.08,
        "stem": [(124, 106, 86), (114, 98, 80), (134, 114, 92)],
        "leaf": [(78, 120, 50), (70, 110, 44), (86, 130, 56)],
        "flush": [(104, 152, 66), (96, 142, 60)],
        "dead": [],
        "twig": [(116, 100, 84), (106, 92, 78)],
        "kind": "spray",
    },
    "yew": {
        "seed": 5400, "n": 10, "h": 1.5, "lean": (54, 70), "bend": 0.06,
        "stem": [(96, 128, 62), (88, 118, 56)],
        "leaf": [(44, 82, 38), (38, 74, 34), (50, 90, 42)],
        "flush": [(96, 150, 66), (88, 140, 60)],
        "dead": [],
        "twig": [(96, 128, 62)],
        "kind": "needles",
    },
}

GROW = {"sprouts": 0.17, "young": 0.5, "mature": 1.0, "dormant": 1.0}


def _at(base, top, t):
    return tuple(base[q] + (top[q] - base[q]) * t for q in range(3))


def _lobed(g, p, ya, cols):
    """An oak leaf: a short blade with rounded lobes either side."""
    d = (math.cos(ya), 0.0, math.sin(ya))
    s = (-d[2], 0.0, d[0])
    for k in range(4):
        t = 0.025 + k * 0.03
        c = (p[0] + d[0] * t, p[1] - 0.005 * k, p[2] + d[2] * t)
        g.put(c[0], c[1], c[2], g.pick(cols))
        w = 0.045 if k % 2 == 0 else 0.03   # the lobes and the bays between them
        g.put(c[0] + s[0] * w, c[1], c[2] + s[2] * w, g.pick(cols))
        g.put(c[0] - s[0] * w, c[1], c[2] - s[2] * w, g.pick(cols))


def _leaf(g, look, p, ya, cols, size):
    kind = look["kind"]
    if kind == "lobed":
        _lobed(g, (p[0] + math.cos(ya) * 0.02, p[1], p[2] + math.sin(ya) * 0.02), ya, cols)
    elif kind == "small":
        g.disc((p[0] + math.cos(ya) * 0.06, p[1] - 0.02, p[2] + math.sin(ya) * 0.06), 0.04 * size, cols)
    elif kind == "spray":
        # a rough oval leaf held flat, lopsided at its foot like elm's
        g.disc((p[0] + math.cos(ya) * 0.09, p[1] - 0.01, p[2] + math.sin(ya) * 0.09), 0.065 * size, cols)
        g.put(p[0] + math.cos(ya) * 0.17, p[1] - 0.01, p[2] + math.sin(ya) * 0.17, g.pick(cols))


def _needles(g, base, top, a, cols):
    """Yew: flat dark needles either side of the shoot, all along it."""
    s = (-math.sin(a), 0.0, math.cos(a))
    n = max(2, int(math.dist(base, top) / V))
    for k in range(n):
        p = _at(base, top, 0.12 + 0.88 * k / n)
        for sgn in (1, -1):
            for w in (0.04, 0.08):
                g.put(p[0] + s[0] * w * sgn, p[1] - 0.01, p[2] + s[2] * w * sgn, g.pick(cols), keep=True)


def shoots(tree, stage, var):
    look = LOOKS[tree]
    g = Grid(V, look["seed"] + var * 17 + list(GROW).index(stage))
    grow = GROW[stage]
    h = look["h"] * grow
    n = look["n"] if stage != "sprouts" else look["n"] + 3
    winter = stage == "dormant"
    stem = look["twig"] if winter else look["stem"]
    for a in ring(g, n):
        r0 = g.r.uniform(*RIM)
        base = (math.cos(a) * r0, 0.0, math.sin(a) * r0)
        d = dirv(a, math.radians(g.r.uniform(*look["lean"])))
        sh = h * g.r.uniform(0.6, 1.0)
        if tree == "elm" and stage != "sprouts":
            # zigzag: each length of shoot turns a little from the last
            pts = [base]
            for k in range(4):
                turn = a + (0.35 if k % 2 else -0.35)
                dd = dirv(turn, math.radians(g.r.uniform(*look["lean"])))
                q = pts[-1]
                pts.append((q[0] + dd[0] * sh / 4, q[1] + dd[1] * sh / 4, q[2] + dd[2] * sh / 4))
            for p0, p1 in zip(pts, pts[1:]):
                g.line(p0, p1, stem)
            top = pts[-1]
        else:
            top = g.curve(base, d, sh, sh * look["bend"], stem)
        if stage in ("young", "mature", "dormant") and sh > 0.5:
            # a side twig or two off the upper half
            for k in range(1 if stage == "young" else 2):
                p = _at(base, top, g.r.uniform(0.5, 0.8))
                ta = a + g.r.choice((-1, 1)) * g.r.uniform(0.6, 1.1)
                tw = g.curve(p, dirv(ta, math.radians(40)), sh * 0.25, sh * 0.03, stem)
                if not winter and look["kind"] != "needles":
                    _leaf(g, look, tw, ta, look["leaf"], 1.0)
        if look["kind"] == "needles":
            cols = look["flush"] if stage == "sprouts" else look["leaf"]
            _needles(g, base, top, a, cols)
            continue
        if winter:
            if look["dead"] and g.r.random() < 0.5:
                # young oak keeps some dead brown leaves through the winter
                _leaf(g, look, top, a, look["dead"], 1.0)
            continue
        cols = look["flush"] if stage == "sprouts" else look["leaf"]
        size = 0.75 if stage == "sprouts" else 1.0
        leaves = max(2, int(sh / 0.16))
        for s in range(leaves):
            t = (0.3 if stage != "sprouts" else 0.5) + (0.7 if stage != "sprouts" else 0.5) * s / leaves
            p = _at(base, top, t)
            ya = a + (s % 2 - 0.5) * 2.4 + g.r.uniform(-0.4, 0.4)
            _leaf(g, look, p, ya, cols, size)
        _leaf(g, look, top, a, cols, size)
    return g


def _make(tree):
    return lambda stage, var: shoots(tree, stage, var)


SPECIES = {
    "oak_shoots": (_make("oak"), ["sprouts", "young", "mature", "dormant"]),
    "birch_shoots": (_make("birch"), ["sprouts", "young", "mature", "dormant"]),
    "elm_shoots": (_make("elm"), ["sprouts", "young", "mature", "dormant"]),
    "yew_shoots": (_make("yew"), ["sprouts", "young", "mature"]),
}
