"""Far plant sprites drawn from the plants' voxel models (Block, question 1152:
"render new far sprites from the voxel models, two per stage, so near and far
match").

A plant past MODEL_FAR_M is a pair of crossed quads showing one 64 x 64 sprite
per stage and variant (data/textures.json "entities" "plant.<species>_<stage>":
plant_<species>_<stage>_<n>.png).  This draws each sprite from the voxel model
of the same stage and variant (data/textures.json "models" "plant.<species>_
<stage>": voxel:plant.<species>_<stage>_<n>), so a plant keeps its shape,
size and colours as you walk up to it.

How a sprite is made:
  * the model is drawn from one side (turned YAW degrees off the cell grid, so
    a plant shows some depth), horizontal, orthographic, with a little shade
    by face so its cells read;
  * the sprite's frame is square and as big as the model's height or turned
    width, whichever is more (S metres); the game draws the quad S metres
    square (EntityViews._plant_instance, `data/far_art.json` "sprite_frames"),
    so the far sprite is exactly the near model's size, and the model fills
    the 64 pixels;
  * colours are the cells' colours times SEEN (the world dims voxel models by
    0.66, VoxelItems.SEEN) since a sprite is not dimmed again;
  * drawn at 4 times the size and boiled down: a pixel is drawn when at least
    half of it is covered; its colour is the mean of its covered samples;
    clear pixels are saved black (the shader undoes that, see
    entity_textured.gdshader).

Run from the repository root (needs numpy and Pillow):
    python3 tools/plants/far_sprites.py [--out DIR] [species,...]
Without --out it writes assets/textures/entities/plant_*.png in place and the
frame sizes into data/far_art.json "sprite_frames" (other keys kept).
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

SIZE = 64          # sprite size in pixels (the texture array's layer size)
SS = 4             # samples per pixel along a side
YAW = 24.0         # degrees the model is turned before it is drawn
SEEN = 0.66        # VoxelItems.SEEN
FRAME_M = 0.6      # the sprite quad's own size in metres (EntityViews._cross_quads)
FAR_ART = "data/far_art.json"
MODEL_FILES = ["assets/models/voxel_plants.json", "assets/models/voxel_scenes.json", "assets/models/voxel_plants_pulses.json"]
# The face shades (top, the two sides turned toward and away from the light).
SHADE_TOP = 1.0
SHADE_A = 0.86
SHADE_B = 0.74


def load_models():
    out = {}
    for f in MODEL_FILES:
        with open(f) as fh:
            d = json.load(fh)
        for k, v in d.items():
            if k.startswith("plant."):
                out[k] = v
    return out


def render(model, yaw=YAW, size=SIZE, ss=SS, seen=SEEN):
    """The sprite (size x size x 4 uint8) of one voxel model and the side of
    its square frame in metres: the frame is as big as the model's height or
    its turned width, whichever is more, so the model fills the sprite and
    the game draws the quad S metres square (the model's own size, so near
    and far match). The model stands on the frame's bottom edge."""
    v = float(model["v"])
    if "parts" in model:   # a scene model (voxel_scenes.json): cells of all its parts
        allc = [c for part in model["parts"].values() for c in part["c"]]
        org = model.get("o", [0.0, 0.0, 0.0])
    else:
        allc = model["c"]
        org = model["o"]
    cells = np.array(allc, dtype=np.float32)
    cx = (cells[:, 0] + 0.5) * v + org[0]
    cy = (cells[:, 1] + 0.5) * v + org[1]
    cz = (cells[:, 2] + 0.5) * v + org[2]
    col = cells[:, 3:6]
    if col.max() > 1.5:
        col = col / 255.0
    cy = cy - (cy.min() - v * 0.5)           # stand on y 0
    cx = cx - (cx.min() + cx.max()) * 0.5    # centre in x and z
    cz = cz - (cz.min() + cz.max()) * 0.5
    th = math.radians(yaw)
    cs, sn = math.cos(th), math.sin(th)
    sx = cx * cs + cz * sn          # screen x
    dp = -cx * sn + cz * cs         # depth (bigger = nearer)
    half = (abs(cs) + abs(sn)) * v * 0.5      # the cell's screen half-width
    top = float(cy.max()) + v * 0.5
    ext = float(sx.max() - sx.min()) + 2 * half
    frame = max(top, ext) * 1.03
    frame = math.ceil(frame * 100.0) / 100.0   # centimetres
    n = size * ss
    px_per_m = n / frame
    rgb = np.zeros((n, n, 3), np.float32)
    hit = np.zeros((n, n), bool)
    zb = np.full((n, n), -1e9, np.float32)
    order = np.argsort(dp)
    for i in order:
        x0 = int(math.floor((sx[i] - half) * px_per_m + n * 0.5))
        x1 = int(math.ceil((sx[i] + half) * px_per_m + n * 0.5))
        y1 = n - int(math.floor((cy[i] - v * 0.5) * px_per_m))
        y0 = n - int(math.ceil((cy[i] + v * 0.5) * px_per_m))
        x0, x1 = max(x0, 0), min(x1, n)
        y0, y1 = max(y0, 0), min(y1, n)
        if x1 <= x0 or y1 <= y0:
            continue
        sub = zb[y0:y1, x0:x1]
        m = sub <= dp[i]
        if not m.any():
            continue
        sub[m] = dp[i]
        # The cell's top row of samples is lit like a top face, the left and
        # right edges like the two sides, the rest as its front.
        shade = np.full(m.shape, 0.92, np.float32)
        shade[0, :] = SHADE_TOP
        shade[:, 0] = SHADE_A
        shade[:, -1] = SHADE_B
        block = rgb[y0:y1, x0:x1]
        block[m] = (col[i][None, :] * shade[m][:, None])
        hit[y0:y1, x0:x1][m] = True
    # Boil down: coverage and mean colour of the covered samples.
    hit4 = hit.reshape(size, ss, size, ss)
    cover = hit4.sum(axis=(1, 3)).astype(np.float32)
    rgb4 = (rgb * hit[..., None]).reshape(size, ss, size, ss, 3).sum(axis=(1, 3))
    mean = rgb4 / np.maximum(cover, 1.0)[..., None]
    on = cover >= (ss * ss) * 0.5
    out = np.zeros((size, size, 4), np.uint8)
    lin = np.clip(mean * seen, 0.0, 1.0)
    out[..., :3] = np.where(on[..., None], (lin * 255.0 + 0.5), 0).astype(np.uint8)
    out[..., 3] = np.where(on, 255, 0).astype(np.uint8)
    return out, frame


def sprite_jobs(species_filter=None):
    """[(png path, model key)] for every plant sprite that has a voxel model."""
    with open("data/textures.json") as fh:
        t = json.load(fh)
    entities = dict(t["entities"])
    if os.path.isdir("data/textures"):   # per-feature parts (DataParts)
        for name in sorted(os.listdir("data/textures")):
            if name.endswith(".json"):
                with open(os.path.join("data/textures", name)) as fh:
                    entities.update(json.load(fh).get("entities", {}))
    models = load_models()
    jobs = []
    for key, files in entities.items():
        if not key.startswith("plant.") or isinstance(files, str):
            continue
        sp_stage = key[len("plant."):]
        for n, f in enumerate(files, 1):
            mk = "plant.%s_%d" % (sp_stage, n)
            if mk not in models:
                continue
            if species_filter and not any(sp_stage.startswith(s + "_") for s in species_filter):
                continue
            jobs.append((f, mk))
    return jobs, models


def main():
    args = sys.argv[1:]
    out_dir = "assets/textures/entities"
    in_place = "--out" not in args
    if "--out" in args:
        i = args.index("--out")
        out_dir = args[i + 1]
        del args[i:i + 2]
    species = args[0].split(",") if args else None
    os.makedirs(out_dir, exist_ok=True)
    jobs, models = sprite_jobs(species)
    frames = {}
    for f, mk in jobs:
        img, frame = render(models[mk])
        Image.fromarray(img, "RGBA").save(os.path.join(out_dir, f + ".png"))
        frames[f] = frame
    if in_place:
        art = {}
        if os.path.exists(FAR_ART):
            with open(FAR_ART) as fh:
                art = json.load(fh)
        art.setdefault("sprite_frames", {}).update(frames)
        art["sprite_frames"] = dict(sorted(art["sprite_frames"].items()))
        with open(FAR_ART, "w") as fh:
            json.dump(art, fh, indent="\t")
            fh.write("\n")
    else:
        with open(os.path.join(out_dir, "frames.json"), "w") as fh:
            json.dump(frames, fh, indent=0, sort_keys=True)
    print("%d sprites written to %s" % (len(jobs), out_dir))


if __name__ == "__main__":
    main()
