"""Box models of the class tunics lying folded on the ground (Classes,
ClassClothes), in voxel_items.json's box format, written to
assets/models/voxel_items_classes.json and merged by VoxelItems.

Each tunic is folded flat: a body of cloth in two layers with the sleeves
folded in, and its trade piece on top (fur collar, grass cape, leather apron,
hide mantle, fleece, clay apron). Colours follow ClassClothes.

Run: python3 -I tools/items/class_tunic_art.py <repo>
"""
import json
import random
import sys

C = 0.02   # cell size, metres
W, D = 16, 14   # folded body, cells

TUNICS = {
    # cloth, accent, accent kind
    "hunter_vest": ((150, 104, 66), (176, 150, 112), "collar"),
    "forager_tunic": ((136, 116, 82), (150, 160, 78), "cape"),
    "toolmaker_tunic": ((170, 156, 124), (96, 66, 42), "apron"),
    "firekeeper_tunic": ((92, 84, 74), (150, 104, 66), "mantle"),
    "herder_vest": ((150, 136, 104), (232, 224, 204), "fleece"),
    "potter_tunic": ((168, 134, 106), (140, 100, 76), "apron"),
    "smith_tunic": ((92, 84, 74), (84, 60, 40), "apron"),
    "miller_tunic": ((206, 198, 180), (172, 164, 146), "apron"),
    "carpenter_tunic": ((170, 156, 124), (96, 66, 42), "strap"),
}


def shade(c, rng):
    k = rng.choice([0.88, 0.94, 1.0, 1.0, 1.06])
    return [max(0, min(255, int(v * k))) for v in c]


def accent_at(kind, x, z):
    if kind == "collar":
        return z <= 2 and 3 <= x <= W - 4
    if kind == "cape":
        return z <= 5
    if kind == "mantle":
        return z <= 3 or (z <= 6 and 4 <= x <= W - 5)
    if kind == "apron":
        return 5 <= x <= W - 6 and z >= 2
    if kind == "strap":
        return 9 <= x <= 10 or (z >= 9 and x <= 4)
    if kind == "fleece":
        return x <= 3 or x >= W - 4 or z <= 1
    return False


def model(cid, cloth, accent, kind):
    rng = random.Random(cid)
    boxes = []
    ox, oz = -W * C / 2, -D * C / 2
    for z in range(D):
        for x in range(W):
            # the bottom layer: the whole folded body
            c = shade(cloth, rng)
            boxes.append([x, 0, z, c])
            # the top layer: the folded sleeves leave the corners single
            if (z < 3 and (x < 2 or x >= W - 2)):
                continue
            top = accent if accent_at(kind, x, z) else cloth
            boxes.append([x, 1, z, shade(top, rng)])
    out = []
    for x, y, z, c in boxes:
        out.append([round(ox + x * C, 4), round(y * C * 0.75, 4), round(oz + z * C, 4),
                    round(ox + (x + 1) * C, 4), round((y + 1) * C * 0.75, 4), round(oz + (z + 1) * C, 4)] + c)
    return out


def main():
    repo = sys.argv[1]
    d = {"_about": "Box models of the class tunics lying folded on the ground (Classes), in voxel_items.json's box format, merged by VoxelItems. Made by tools/items/class_tunic_art.py; regenerate, don't hand-edit."}
    for cid, (cloth, accent, kind) in TUNICS.items():
        d[cid] = model(cid, cloth, accent, kind)
    with open(repo + "/assets/models/voxel_items_classes.json", "w") as f:
        f.write("{\n")
        keys = list(d)
        for i, k in enumerate(keys):
            f.write("  %s: %s%s\n" % (json.dumps(k), json.dumps(d[k], separators=(",", ":")), "," if i < len(keys) - 1 else ""))
        f.write("}\n")


main()
