"""Block texture for slate roofs (Block, 2026-12-28; docs/roadmap/slate-roofs.md),
64 px per 1 m face in the style of docs/texture_style.md (flat light, seamless, restrained detail):
  slate_roof   courses of thin dark blue-grey slates, each course 8 px high and lapped over the
               one below, the joints between slates broken from course to course, every slate a
               little different in tone, a dark shadow under each course's lower edge and a faint
               light edge on its top, so the courses read from far away
usage: python3 -I tools/ground/slate_roof_textures.py [OUT_DIR]   (from the repository root)"""
import sys
import numpy as np
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/textures/blocks"
N = 64
ROW = 8      # pixels a course shows
W = 16       # pixels a slate is wide
SLATE = np.asarray((54, 60, 72), np.float32)


def main():
    r = np.random.default_rng(100701)
    a = np.zeros((N, N, 3), np.float32) + SLATE
    fine = r.standard_normal((N, N)).astype(np.float32)
    for row in range(N // ROW):
        off = (W // 2) * (row % 2) + int(r.integers(0, 3)) * 0   # lapped joints: half a slate along each course
        for k in range(N // W):
            x0 = (k * W + off) % N
            tone = float(r.uniform(0.86, 1.14))
            tint = np.asarray((r.uniform(-3, 3), r.uniform(-2, 3), r.uniform(-2, 4)), np.float32)
            for dx in range(W):
                x = (x0 + dx) % N
                for dy in range(ROW):
                    y = row * ROW + dy
                    c = SLATE * tone + tint
                    c = c + fine[y, x] * 2.0
                    if dy == 0:
                        c = c * 1.1 + 4          # the light edge of the course
                    if dy >= ROW - 2:
                        c = c * (0.78 if dy == ROW - 1 else 0.88)   # shadow under the course
                    if dx == 0:
                        c = c * 0.74              # the joint between slates
                    a[y, x] = c
    # the odd chipped corner, so no two slates look stamped
    for _ in range(9):
        x, y = int(r.integers(0, N)), int(r.integers(0, N))
        a[y % N, x % N] *= 0.82
    Image.fromarray(np.clip(a + 0.5, 0, 255).astype(np.uint8), "RGB").save("%s/slate_roof.png" % OUT)
    print("wrote slate_roof")


if __name__ == "__main__":
    main()
