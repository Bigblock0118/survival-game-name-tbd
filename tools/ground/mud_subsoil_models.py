"""Ground models for the subsoil and mud items (question 98801, 98802).

The heaps are the game's own dirt heap (assets/models/voxel_items.json, "dirt")
with its two browns swapped for paler subsoil and dark wet mud colours.
Writes assets/models/voxel_items_mud_subsoil.json.
Run from the repository root: python3 -I tools/ground/mud_subsoil_models.py
"""
import json

SRC = "assets/models/voxel_items.json"
OUT = "assets/models/voxel_items_mud_subsoil.json"

LIGHT, DARK = (142, 106, 74), (98, 70, 48)
SWAPS = {
    "subsoil": {LIGHT: (176, 140, 94), DARK: (142, 110, 72)},
    "mud": {LIGHT: (78, 64, 48), DARK: (52, 42, 32)},
}


def main():
    dirt = json.load(open(SRC))["dirt"]
    out = {"_about": "Ground heaps of subsoil and mud (tools/ground/mud_subsoil_models.py): the dirt heap in other colours."}
    for name, swap in SWAPS.items():
        boxes = []
        for b in dirt:
            col = tuple(b[6:9])
            r, g, bl = swap.get(col, col)
            boxes.append(b[:6] + [r, g, bl])
        out[name] = boxes
    json.dump(out, open(OUT, "w"), separators=(",", ":"))
    print("wrote", OUT)


main()
