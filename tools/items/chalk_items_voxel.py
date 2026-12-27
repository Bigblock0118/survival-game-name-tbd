#!/usr/bin/env python3
"""Ground models of the chalk items (Block, 2026-12-27): box models in
voxel_items.json's format, made by recolouring the game's own models of
limestone rubble, ochre powder, red paint and red water paint white, like the
icons (tools/ground/chalk_textures.py).

Run from the repository root: python3 tools/items/chalk_items_voxel.py
Writes assets/models/voxel_items_chalk.json.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def white_of(c):
    r, g, b = c
    mx, mn = max(c), min(c)
    sat = (mx - mn) / max(mx, 1)
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    if r > g * 1.35 and sat > 0.45:
        v = int(min(250, 150 + lum * 0.62))
        return [v, v, int(v * 0.97)]
    return list(c)


def paler(c):
    return [int(min(255, v * 0.55 + k * 0.45)) for v, k in zip(c, (250, 249, 236))]


def main():
    src = json.load(open(os.path.join(ROOT, "assets", "models", "voxel_items.json")))
    out = {"_about": "Box models of the chalk items lying on the ground (voxel_items.json's format), merged over it by VoxelItems. Made by tools/items/chalk_items_voxel.py; regenerate, don't hand-edit."}
    for new, old, f in [("chalk_rubble", "limestone_rubble", paler), ("chalk_powder", "ochre_powder", white_of),
			("white_paint", "red_paint", white_of), ("white_water_paint", "red_water_paint", white_of)]:
        out[new] = [b[:6] + f(b[6:9]) for b in src[old]]
    with open(os.path.join(ROOT, "assets", "models", "voxel_items_chalk.json"), "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
        fh.write("\n")


if __name__ == "__main__":
    main()
