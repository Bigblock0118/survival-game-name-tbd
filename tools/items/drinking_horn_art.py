"""Draw the drinking horn's icon, voxel model and optional preview from the same cells.

Run at the repository root: python tools/items/drinking_horn_art.py [PREVIEW.png]
"""
import json
import math
from pathlib import Path
import sys

from PIL import Image, ImageDraw

import voxel_icons
from moor_art import Grid


def horn():
    grid = Grid(0.018)
    body = [(138, 114, 85), (149, 124, 94), (128, 106, 83)]
    rim = [(175, 154, 126), (161, 141, 115)]
    soot = [(86, 75, 63), (99, 83, 67)]
    for x in range(-11, 12):
        distance = (x + 11) / 22
        radius = 1.25 + 4.5 * distance
        centre_y = round(6 * (1 - distance) ** 3 + radius)
        width = math.ceil(radius)
        for y in range(centre_y - width, centre_y + width + 1):
            for z in range(-width, width + 1):
                radial = math.hypot((y - centre_y) / 0.86, z)
                if radial > radius or (x > -6 and radial < radius - 1.6):
                    continue
                shades = body
                if x == 11:
                    shades = rim
                elif x < -5 or (y < centre_y and (x + 2 * z) % 7 in (0, 1)):
                    shades = soot
                elif x > -6 and radial < radius - 0.8:
                    shades = [(91, 75, 62), (105, 88, 71)]
                grid.put(x, y, z, shades[(x * 5 + y * 3 + z * 7) % len(shades)])
    return grid


def main():
    model = horn()
    cells = model.cells()
    options = {"yaw": math.radians(-40), "lay": False}
    icon = voxel_icons.render(cells, **options)
    icon.save("assets/textures/items/drinking_horn.png")
    boxes = {"drinking_horn": model.boxes()}
    Path("assets/models/voxel_items_aurochs_horn.json").write_text(
        json.dumps(boxes, separators=(",", ":")) + "\n", encoding="utf-8"
    )
    if len(sys.argv) > 1:
        preview = Image.new("RGBA", (600, 340), (44, 41, 38, 255))
        preview.alpha_composite(voxel_icons.render(cells, size=300, **options), (0, 10))
        preview.alpha_composite(
            voxel_icons.render(cells, size=300, yaw=math.radians(-72), lay=False), (300, 10)
        )
        draw = ImageDraw.Draw(preview)
        draw.text((110, 309), "Drinking horn", fill=(220, 208, 190))
        draw.text((419, 309), "Open rim", fill=(220, 208, 190))
        preview.save(sys.argv[1])


if __name__ == "__main__":
    main()
