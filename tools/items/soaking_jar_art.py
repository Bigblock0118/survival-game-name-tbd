"""Box models of the soaking jar items lying on the ground (Block, question
3534 (b)): the unfired and fired soaking jar and oak bark, the same boxes as
their icons (the art generator's textures/generator/soaking_jar_icons_voxel.py
in the project files, and PotModels.BOXES["soaking_jar"]), in metres.
Writes assets/models/voxel_items_soaking.json, merged over voxel_items.json
by VoxelItems. Run from the repository root:
    python3 -I tools/items/soaking_jar_art.py
"""
import json

OUT = "assets/models/voxel_items_soaking.json"
GREEN = (152, 152, 146)
FIRED = (194, 88, 56)
RIM = (164, 92, 58)
BARK_OUT = (96, 84, 72)
BARK_RIDGE = (70, 62, 54)
BARK_IN = (196, 124, 70)

JAR = [[-13, 0, -13, 13, 2, 13], [-18, 2, -18, 18, 8, 18], [-21.5, 8, -21.5, 21.5, 30, 21.5],
       [-18, 30, -18, 18, 36, 18], [-14, 36, -14, 14, 39, 14]]
MOUTH = [[-12, 39, -12, 12, 46, -9.5], [-12, 39, 9.5, 12, 46, 12], [-12, 39, -9.5, -9.5, 46, 9.5], [9.5, 39, -9.5, 12, 46, 9.5]]


def boxes(parts):
    return [[round(v / 100.0, 4) for v in b] + list(c) for b, c in parts]


def jar(c, rim, ribs=False):
    m = [(b, c) for b in JAR] + [(b, rim) for b in MOUTH]
    m.append(([-9.5, 39, -9.5, 9.5, 40, 9.5], tuple(int(v * 0.55) for v in c)))
    if ribs:
        for y in (14, 20, 26):
            m.append(([-22, y - 0.5, -22, 22, y + 0.5, 22], c))
    return m


def bark():
    m = []
    for (x0, x1, z0, z1, y0) in ((-15, 9, -10, -2, 0), (-9, 14, 1, 9, 0), (-12, 11, -5, 4, 3.0)):
        m.append(([x0, y0, z0 + 1, x1, y0 + 1.4, z1 - 1], BARK_IN))
        m.append(([x0, y0 + 0.6, z0, x1, y0 + 2.2, z0 + 1], BARK_IN))
        m.append(([x0, y0 + 0.6, z1 - 1, x1, y0 + 2.2, z1], BARK_IN))
        m.append(([x0 + 0.5, y0 + 1.4, z0 + 1, x1 - 0.5, y0 + 2.8, z1 - 1], BARK_OUT))
        for k in range(int((x1 - x0) // 5)):
            xx = x0 + 2 + k * 5
            m.append(([xx, y0 + 2.8, z0 + 1.5, xx + 1.8, y0 + 3.4, z1 - 1.5], BARK_RIDGE))
    return m


if __name__ == "__main__":
    models = {"unfired_soaking_jar": jar(GREEN, GREEN, True), "soaking_jar": jar(FIRED, RIM), "oak_bark": bark()}
    lines = ['  "_about": ' + json.dumps("Box models in voxel_items.json's format for the soaking jar items, merged over it by VoxelItems (one entry a line). Made by tools/items/soaking_jar_art.py; regenerate, don't hand-edit.")]
    for k in sorted(models):
        lines.append("  %s: %s" % (json.dumps(k), json.dumps(boxes(models[k]), separators=(",", ":"))))
    with open(OUT, "w") as f:
        f.write("{\n" + ",\n".join(lines) + "\n}\n")
    print("wrote", OUT)
