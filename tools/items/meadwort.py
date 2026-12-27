"""Draw a clay cup of Meadwort with a spray of cream flowers."""
from pathlib import Path
from PIL import Image, ImageDraw

folder = Path("assets/textures/items")
cup = Image.new("RGBA", (32, 32))
d = ImageDraw.Draw(cup)
for y, inset in enumerate([3, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 4, 5], 12):
    x, r = 3 + inset, 27 - inset
    for start, end, colour in [(x, r, "#49291e"), (x+1, r-2, "#88442c"),
                               (x+2, r-5, "#bc6741"), (x+3, x+5, "#e49960")]:
        if y < 28 or start == x:
            d.line((start, y, end, y), colour)
for y, pad in enumerate([4, 2, 1, 1, 2, 4], 13):
    d.line((3+pad, y, 27-pad, y), "#ffd091")
    if 13 < y < 18:
        d.line((4+pad, y, 26-pad, y), "#e69722" if y > 14 else "#a65313")
d.line((8, 16, 14, 16), "#ffe884")
for x, y in [(18, 7), (23, 5), (27, 9)]:
    d.line((17, 16, x, y), "#564227", 2)
    d.rectangle((x-2, y-1, x+2, y+2), "#ba8846")
    for u, v in [(-2, 0), (0, -2), (2, 0), (0, 1)]:
        d.rectangle((x+u-1, y+v-1, x+u, y+v), "#fff6ce")
d.polygon([(18, 14), (13, 13), (11, 10), (16, 11)], "#708342")
d.polygon([(19, 15), (23, 12), (27, 12), (24, 15)], "#536531")
cup.resize((64, 64), Image.Resampling.NEAREST).save(folder / "meadwort.png")
sheet = Image.new("RGB", (576, 192), "#28282b")
for i, name in enumerate(["water_jar", "meadwort", "meadowsweet_tops"]):
    icon = Image.open(folder / (name + ".png")).convert("RGBA")
    icon = icon.resize((192, 192), Image.Resampling.NEAREST)
    sheet.paste(icon, (192*i, 0), icon)
sheet.save("docs/previews/meadwort-preview.png")
