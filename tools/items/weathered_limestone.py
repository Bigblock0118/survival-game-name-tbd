"""Original 64 px seamless high limestone and a review strip. Python + Pillow."""
from pathlib import Path
from random import Random
from math import cos, sin, tau, hypot
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
BLOCKS = ROOT / "assets/textures/blocks"
rng = Random(3820)
N = 64
rock = Image.new("RGB", (N, N))
grids = {k: [[rng.uniform(-1, 1) for _ in range(k)] for _ in range(k)]
         for k in (3, 7, 16, 32)}

def noise(k, x, y):
    u, v = x*k/N, y*k/N
    i, j = int(u), int(v)
    a, b = u-i, v-j
    grid = grids[k]
    def row(r):
        return grid[r % k][i % k]*(1-a) + grid[r % k][(i+1) % k]*a
    return row(j)*(1-b) + row(j+1)*b

for y in range(N):
    for x in range(N):
        n = sum(w*noise(k, x, y) for k, w in zip(grids, (14, 10, 6, 5)))
        n += rng.gauss(0, 3)
        seam = abs(sin(tau*(y + 4*noise(3,x,y) + noise(16,x,y))/N))
        if seam < .065:
            n -= 18*(1-seam/.065)
        rock.putpixel((x,y), tuple(round(c+n) for c in (118,121,119)))

for _ in range(17):
    x, y = rng.randrange(N), rng.randrange(N)
    for _ in range(rng.randint(2, 6)):
        u, v = x+rng.randint(-4,4), y+rng.randint(-3,3)
        radius = rng.uniform(.6, 2.6)
        for i in range(-3,4):
            for j in range(-3,4):
                d = hypot(i, j*1.2) + rng.uniform(-.6,.6)
                if d < radius:
                    shift = rng.randint(-9,9) + (13 if d > radius-.8 else 0)
                    rock.putpixel(((u+i)%N,(v+j)%N), tuple(c+shift for c in (136,141,98)))
rock.save(BLOCKS / "weathered_limestone.png")

if __name__ == "__main__":
    # Reference colours from blocks.gdshader, before lighting.
    snow = Image.new("RGB", (N,N))
    for y in range(N):
        for x in range(N):
            f = rng.uniform(.94,1)
            snow.putpixel((x,y), tuple(round(c*255*f) for c in (.86,.89,.93)))
    strip = Image.new("RGB",(832,326),"#242925")
    pen = ImageDraw.Draw(strip)
    for idx,(name,tile) in enumerate([("Lowland limestone",Image.open(BLOCKS/"limestone_top.png")),
                                      ("Weathered limestone",rock),("Snow colour reference",snow)]):
        xx = 16+272*idx
        strip.paste(tile.resize((256,256),Image.Resampling.NEAREST),(xx,16))
        pen.text((xx,286),name,fill="#f1ecd9",font=ImageFont.load_default(size=19))
    strip.save(ROOT/"docs/previews/mountain-limestone.png")
