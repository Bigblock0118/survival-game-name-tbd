#!/usr/bin/env python3
"""Writes the two bark graphs of the card-tree trial (Block, 2026-12-28).

Material Maker 1.8 graphs: an anisotropic fBm bent by a second noise, coloured
dark in the fissures and lighter on the plates, with the same values as its
depth. Oak: long upright fissures. Spruce: short flaky scales.

    python3 tools/trees/card_proto/make_bark_ptex.py

Then export with tools/materials/export.gd (arrives with pull request 1154) and
copy the albedo pictures here as bark_oak.png and bark_spruce.png.
"""
import json
from pathlib import Path

OUT = Path(__file__).parent

# Colour stops from the bottom of the fissures to the top of the plates.
BARK = {
    "oak": {"scale": (11, 2), "warp": 0.05, "stops": [
        (0.30, (44, 36, 33)), (0.43, (68, 57, 47)), (0.55, (98, 86, 68)), (0.72, (122, 110, 88))]},
    "spruce": {"scale": (9, 6), "warp": 0.035, "stops": [
        (0.30, (50, 34, 32)), (0.43, (82, 56, 45)), (0.56, (108, 78, 60)), (0.72, (132, 102, 82))]},
}


def fbm(name, x, y, iterations, seed, at):
    return {"name": name, "type": "fbm2", "seed_int": seed, "node_position": {"x": 0, "y": at},
            "parameters": {"noise": 1, "scale_x": x, "scale_y": y, "folds": 0, "iterations": iterations,
                           "persistence": 0.65, "offset": 0}}


def graph(kind):
    k = BARK[kind]
    points = [{"a": 1, "r": r / 255, "g": g / 255, "b": b / 255, "pos": p} for p, (r, g, b) in k["stops"]]
    nodes = [
        fbm("plates", k["scale"][0], k["scale"][1], 4, 11, 0),
        fbm("bend", 3, 4, 3, 23, 260),
        {"name": "bent", "type": "warp", "seed_int": 31, "node_position": {"x": 320, "y": 0},
         "parameters": {"mode": 0, "amount": k["warp"], "eps": 0.05}},
        {"name": "colour", "type": "colorize", "seed_int": 41, "node_position": {"x": 640, "y": 0},
         "parameters": {"gradient": {"type": "Gradient", "interpolation": 0, "points": points}}},
        {"name": "Material", "type": "material", "node_position": {"x": 960, "y": 0},
         "parameters": {"albedo_color": {"a": 1, "r": 1, "g": 1, "b": 1, "type": "Color"}, "ao": 1,
                        "depth_scale": 1, "emission_energy": 1, "metallic": 0, "normal": 1,
                        "roughness": 1, "size": 8, "sss": 0}},
    ]
    wires = [("plates", "bent", 0), ("bend", "bent", 1), ("bent", "colour", 0),
             ("colour", "Material", 0), ("bent", "Material", 6)]
    return {"type": "graph", "name": "material", "label": "Graph", "node_position": {"x": 0, "y": 0},
            "parameters": {}, "nodes": nodes,
            "connections": [{"from": a, "from_port": 0, "to": b, "to_port": p} for a, b, p in wires]}


for kind in BARK:
    (OUT / ("bark_%s.ptex" % kind)).write_text(json.dumps(graph(kind), indent=1) + "\n")
