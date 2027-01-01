"""Icons and ground models for the stone village's building pieces (Block, 2026-12-30:
"a medieval stone village all dark stone and stone walls iron bars, cobble streets").

  dark_stone_block  squared basalt in four courses, the joints crossed
  cobble_paving     round stones bedded in a square of earth
  iron_bars         five upright bars held by two flat cross bars
The block faces they wear in the world are Material Maker graphs (tools/materials/:
dark_stone_block, cobble_paving, wrought_iron). This writes the inventory icons in
`assets/textures/items/` and the ground models in `assets/models/voxel_items_stone_village.json`
(boxes in metres, centred on x and z, base at y = 0). With a third argument it writes a preview sheet.

usage (from the repository root, needs numpy and Pillow):
  python3 tools/items/stone_village_art.py GENERATOR_DIR [SHEET.png]
GENERATOR_DIR holds pottery_icons_voxel.py (textures/generator in the project files).
Run `godot --headless --path . --import` afterwards for the new images.
"""
import json
import os
import random
import sys

from PIL import Image

GEN = sys.argv[1]
SHEET = sys.argv[2] if len(sys.argv) > 2 else None
sys.path.insert(0, GEN)
_args = sys.argv
sys.argv = [_args[0], "/tmp/stone_village_icons"]   # pottery_icons_voxel reads OUT from argv[1] on import
import pottery_icons_voxel as pv   # noqa: E402
sys.argv = _args

ICON_DIR = "assets/textures/items"
BOX_FILE = "assets/models/voxel_items_stone_village.json"
DARK = [(84, 85, 92), (72, 74, 82), (96, 96, 101), (66, 67, 75), (89, 87, 90)]
JOINT = (42, 41, 45)
COBBLE = [(98, 98, 101), (84, 85, 90), (112, 110, 109), (76, 77, 83), (104, 100, 97)]
EARTH = (70, 58, 48)
IRON = [(86, 87, 95), (78, 79, 87), (94, 95, 102)]
IRON_FLAT = (70, 71, 78)


def dark_stone_block():
    rnd = random.Random(11)
    b = [[0.8, 0.0, 0.8, 39.2, 35.0, 35.2, JOINT]]
    for j in range(4):
        y0, y1 = j * 9.0, j * 9.0 + 8.5
        cuts = [0.0, 11.0 + rnd.randrange(0, 5), 40.0] if j % 2 else [0.0, 22.0 + rnd.randrange(-2, 5), 40.0]
        for a, c in zip(cuts, cuts[1:]):
            b.append([a + 0.3, y0, 0.0, c - 0.3, y1, 36.0, rnd.choice(DARK)])
    return b


def cobble_paving():
    rnd = random.Random(5)
    b = [[0.0, 0.0, 0.0, 40.0, 3.0, 40.0, EARTH]]
    for i in range(5):
        for k in range(5):
            x, z = 0.8 + i * 7.8 + rnd.uniform(-0.3, 0.5), 0.8 + k * 7.8 + rnd.uniform(-0.3, 0.5)
            w, d = rnd.uniform(5.8, 6.9), rnd.uniform(5.8, 6.9)
            tone = rnd.choice(COBBLE)
            b.append([x, 3.0, z, x + w, 4.6, z + d, tone])
            b.append([x + 1.1, 4.6, z + 1.1, x + w - 1.1, 5.4, z + d - 1.1, tuple(min(255, c + 8) for c in tone)])
    return b


def iron_bars():
    b = []
    for i in range(5):
        x = 3.0 + i * 8.0
        b.append([x, 0.0, 0.6, x + 2.4, 40.0, 3.0, IRON[i % 3]])
    for y in (6.0, 31.0):
        b.append([0.0, y, 0.0, 40.4, y + 3.0, 3.6, IRON_FLAT])
    return b


def lying(boxes):
    """The grille lies flat on the ground: what was up now points along z."""
    return [[b[0], b[2], b[1], b[3], b[5], b[4], b[6]] for b in boxes]


def finish(boxes, scale=0.01):
    """The art generator's export step: metres, centred on x and z, base at y = 0."""
    lo = [min(b[i] for b in boxes) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes) for i in range(3)]
    cx, cz = (lo[0] + hi[0]) / 2, (lo[2] + hi[2]) / 2
    return [[round((b[0] - cx) * scale, 4), round((b[1] - lo[1]) * scale, 4), round((b[2] - cz) * scale, 4),
             round((b[3] - cx) * scale, 4), round((b[4] - lo[1]) * scale, 4), round((b[5] - cz) * scale, 4)] + list(b[6]) for b in boxes]


def main():
    icons = {"dark_stone_block": dark_stone_block(), "cobble_paving": cobble_paving(), "iron_bars": iron_bars()}
    drawn = {}
    for name, boxes in icons.items():
        drawn[name] = pv.render([(b[:6], b[6]) for b in boxes])
        drawn[name].save(os.path.join(ICON_DIR, name + ".png"))
    out = {"_about": "Ground models of the dark stone block, cobble paving and iron bars (tools/items/stone_village_art.py)."}
    for name, boxes in icons.items():
        out[name] = finish(lying(boxes) if name == "iron_bars" else boxes)
    with open(BOX_FILE, "w") as f:
        json.dump(out, f, separators=(",", ":"))
    if SHEET:
        sheet = Image.new("RGBA", (256 * len(drawn), 256), (44, 38, 34, 255))
        for n, im in enumerate(drawn.values()):
            sheet.alpha_composite(im.resize((224, 224), Image.NEAREST).convert("RGBA"), (n * 256 + 16, 16))
        sheet.save(SHEET)
    print("wrote", len(drawn), "icons and ground models")


main()
