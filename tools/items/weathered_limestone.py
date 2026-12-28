"""Draw periodic limestone variants and a four-by-four colour comparison."""
from pathlib import Path
from random import Random
from math import hypot
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageStat

ROOT = Path(__file__).resolve().parents[2]
BLOCKS = ROOT / "assets/textures/blocks"
N = 64


def tile(index):
    rng = Random(38200 + index)
    # Surround the centre tile with copies before filtering so edges wrap.
    field = Image.new("L", (N, N))
    field.putdata([rng.randrange(256) for _ in range(N*N)])
    expanded = Image.new("L", (3*N, 3*N))
    for x in range(3):
        for y in range(3):
            expanded.paste(field, (x*N, y*N))
    layers = []
    for radius, strength in [(5, 3.4), (2, 2.5), (0.65, 1.5)]:
        layer = expanded.filter(ImageFilter.GaussianBlur(radius)).crop((N,N,2*N,2*N))
        stats = ImageStat.Stat(layer)
        layers.append([(v-stats.mean[0])*strength/stats.stddev[0] for v in layer.tobytes()])
    img = Image.new("RGB", (N,N))
    img.putdata([tuple(round(c+sum(values)) for c in (148,148,139))
                 for values in zip(*layers)])
    if index < 0:
        return img
    # Fine bedding, pitting and hairline fractures.
    for _ in range(68):
        x, y = rng.randrange(N), rng.randrange(N)
        v = rng.randrange(5, 15)
        img.putpixel((x,y), tuple(c-v for c in img.getpixel((x,y))))
    for k in range(4):
        x, y = rng.randrange(N), rng.randrange(N)
        slope = rng.choice([-.4, .3, .05]) if k else 1.3
        for j in range(rng.randrange(8,25)):
            p = (x+j)%N, int(y+slope*j)%N
            if rng.random() < .19:
                y += rng.choice([-1,1])
            v = rng.randrange(4,14)
            img.putpixel(p, tuple(c-v for c in img.getpixel(p)))
            q = p[0], (p[1]+1)%N
            img.putpixel(q, tuple(c+v//2 for c in img.getpixel(q)))
    for _ in range([0,1,0,2][index]):
        x, y = rng.randrange(N), rng.randrange(N)
        for _ in range(1):
            u, v = x+rng.randint(-4,4), y+rng.randint(-3,3)
            radius = rng.uniform(2.4, 3.6)
            for i in range(-3,4):
                for j in range(-3,4):
                    d = hypot(i*.85, j*1.1) + rng.uniform(-.55,.55)
                    if d >= radius:
                        continue
                    p = (u+i)%N, (v+j)%N
                    shade = rng.randint(-4,4) + (9 if d > radius-.7 else 0)
                    img.putpixel(p, tuple(round(a*.2+(b+shade)*.8)
                                          for a,b in zip(img.getpixel(p),(131,137,113))))
    return img


if __name__ == "__main__":
    border = tile(-1)
    mask = Image.new("L", (N,N))
    mask.putdata([min(255, 32*min(x,y,N-1-x,N-1-y)) for y in range(N) for x in range(N)])
    rocks = [Image.composite(tile(i), border, mask) for i in range(4)]
    for i, img in enumerate(rocks):
        suffix = "" if not i else "_"+str(i+1)
        img.save(BLOCKS / ("weathered_limestone"+suffix+".png"))
    base = Image.open(BLOCKS/"limestone_top.png").convert("RGB")
    sheet = Image.new("RGB", (1084, 604), "#272b29")
    draw = ImageDraw.Draw(sheet)
    rng = Random(220)
    for side, label in enumerate(["Lowland limestone", "Weathered limestone"]):
        start = 20+side*532
        for y in range(4):
            for x in range(4):
                face = rng.choice(rocks) if side else base
                sheet.paste(face.resize((128,128),Image.Resampling.NEAREST),
                            (start+x*128,20+y*128))
        draw.text((start,549),label,font=ImageFont.load_default(size=23),fill="#eee8da")
    sheet.save(ROOT/"docs/previews/mountain-limestone.png")
