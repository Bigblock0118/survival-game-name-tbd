#!/usr/bin/env python3
"""A tile sheet for block textures: does it read well near, mid and far?

Asked for by Block (2026-12-28). One row per block, three pictures:
the 4x4 test wall from 1 m and from 10 m, and a 16x16 stepped bank from 40 m
(where a fleck that repeats shows as a grid of dots). The 1 m picture is
shrunk to fit; the two far ones are the middle of the screen at its true size,
pixel for pixel.

In the game's own renderer and light (Godot, through tools/lookdev/):

    python3 tools/pictures/tile_sheet.py --blocks limestone,dirt --out sheet.png
    python3 tools/pictures/tile_sheet.py --blocks granite --light dusk --out sheet.png

A quick look at a picture file that isn't wired into the game yet, with no
Godot and no light (tiled 4x4, then shrunk as distance would shrink it):

    python3 tools/pictures/tile_sheet.py --png new_tile.png --out sheet.png

Godot is found as $GODOT or on PATH. Run `godot --headless --path . --import`
after changing a texture, or pass --import. With no display the game is run
under xvfb-run. Without a graphics card use lavapipe (`apt-get install
mesa-vulkan-drivers`); never opengl3, which draws the ground lighter.
"""

import argparse
import math
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SHOTS = [("near", "4x4 wall, 1 m"), ("mid", "4x4 wall, 10 m"), ("far", "16x16 bank, 40 m")]
CELL_W = 640
BAR = 22
FOV_DEG = 75.0
SCREEN_H = 1080   # --png: how big a 1 m tile is on a screen this high


def godot():
    found = os.environ.get("GODOT") or shutil.which("godot") or shutil.which("godot4")
    if not found:
        sys.exit("Godot not found: set GODOT or put godot on PATH (or use --png).")
    return found


def game_shots(blocks, light, folder, do_import, size):
    exe = godot()
    if do_import:
        subprocess.run([exe, "--headless", "--path", ROOT, "--import"], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    cmd = [exe, "--path", ROOT, "--rendering-driver", "vulkan", "--resolution", size,
           "res://tools/lookdev/lookdev.tscn", "--",
           "--sheet=" + folder, "--blocks=" + ",".join(blocks), "--light=" + light]
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY"):
        if not shutil.which("xvfb-run"):
            sys.exit("No display and no xvfb-run.")
        cmd = ["xvfb-run", "-a", "-s", "-screen 0 %sx24" % size] + cmd
    run = subprocess.run(cmd, capture_output=True, text=True)
    wanted = [os.path.join(folder, "%s_%s.png" % (b, s)) for b in blocks for s, _ in SHOTS]
    if run.returncode != 0 or not all(os.path.exists(p) for p in wanted):
        sys.stderr.write(run.stdout + run.stderr)
        sys.exit("The game did not make the pictures.")


def sheet_from_shots(blocks, light, folder, out):
    first = Image.open(os.path.join(folder, "%s_near.png" % blocks[0]))
    cell_h = round(CELL_W * first.height / first.width)
    img = Image.new("RGB", (CELL_W * 3, (cell_h + BAR) * len(blocks)), (30, 30, 30))
    draw = ImageDraw.Draw(img)
    for row, block in enumerate(blocks):
        y = row * (cell_h + BAR)
        for col, (shot, words) in enumerate(SHOTS):
            pic = Image.open(os.path.join(folder, "%s_%s.png" % (block, shot))).convert("RGB")
            if shot == "near":
                pic = pic.resize((CELL_W, cell_h), Image.LANCZOS)
            else:   # the middle of the screen, unshrunk: what a player sees
                left, top = (pic.width - CELL_W) // 2, (pic.height - cell_h) // 2
                pic = pic.crop((left, top, left + CELL_W, top + cell_h))
            img.paste(pic, (col * CELL_W, y + BAR))
            draw.text((col * CELL_W + 6, y + 5), "%s: %s, %s" % (block, words, light), fill=(235, 235, 235))
    img.save(out)


def tile_px(metres):
    """How many pixels a 1 m face covers at this distance."""
    return SCREEN_H / (2.0 * metres * math.tan(math.radians(FOV_DEG / 2.0)))


def flat_sheet(png, out):
    tile = Image.open(png).convert("RGB")
    rows = []
    for metres, tiles in ((1.0, 2), (10.0, 4), (40.0, 16)):
        big = Image.new("RGB", (tile.width * tiles, tile.height * tiles))
        for x in range(tiles):
            for y in range(tiles):
                big.paste(tile, (x * tile.width, y * tile.height))
        side = round(tile_px(metres) * tiles)
        # Nearest up close (as the game draws it), averaged when shrunk (mipmaps).
        how = Image.NEAREST if side >= big.width else Image.BOX
        rows.append(("%d x %d tiles at %g m" % (tiles, tiles, metres), big.resize((side, side), how)))
    width = sum(p.width for _, p in rows) + 12 * (len(rows) - 1)
    img = Image.new("RGB", (max(width, 640), max(p.height for _, p in rows) + BAR), (30, 30, 30))
    draw = ImageDraw.Draw(img)
    x = 0
    for words, pic in rows:
        draw.text((x + 4, 5), words, fill=(235, 235, 235))
        img.paste(pic, (x, BAR))
        x += pic.width + 12
    img.save(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    what = ap.add_mutually_exclusive_group(required=True)
    what.add_argument("--blocks", help="block names from data/blocks.json, comma separated")
    what.add_argument("--png", help="one tile picture, not wired into the game: flat preview")
    ap.add_argument("--out", required=True, help="the sheet to write")
    ap.add_argument("--light", default="noon", choices=["dawn", "noon", "dusk", "campfire", "rain", "snow"])
    ap.add_argument("--size", default="1920x1080", help="screen size each game picture is drawn at")
    ap.add_argument("--import", dest="do_import", action="store_true", help="import changed art first")
    args = ap.parse_args()
    if args.png:
        flat_sheet(args.png, args.out)
    else:
        blocks = [b for b in args.blocks.split(",") if b]
        with tempfile.TemporaryDirectory() as folder:
            game_shots(blocks, args.light, folder, args.do_import, args.size)
            sheet_from_shots(blocks, args.light, folder, args.out)
    print("wrote", args.out)


if __name__ == "__main__":
    main()
