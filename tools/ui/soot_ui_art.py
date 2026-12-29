"""Soot and dull the menu and field guide art for the dreary mood (docs/art_mood.md).

    python3 tools/ui/soot_ui_art.py

Works on assets/ui/ in place. Each treated PNG is marked, so running it again
changes nothing; import_ui_art.py calls it on what it writes, and
make_menu_art.py builds the parchment menu sheet from the treated frame and
page. Icons, meter fills, medallions and the title logo are left alone, so
what you need to spot keeps its colour.
"""
import os
import random
import zlib

from PIL import Image, ImageChops, ImageEnhance
from PIL.PngImagePlugin import PngInfo

MARK = "soot"
# name: (colour kept, brightness, how deep the grime goes, size of a stain in px)
LOOKS = {}
for _names, _look in [
    (["panel", "panel_wide", "chip", "guide_frame", "scroll_track", "scroll_thumb"], (0.40, 0.90, 90, 16)),
    (["slot_normal", "slot_hover", "slot_disabled", "keycap_dark", "tab_normal"], (0.40, 0.90, 70, 10)),
    (["slot_selected", "tab_selected", "keycap", "index_selected", "index_hover"], (0.55, 0.90, 45, 14)),
    (["guide_page"], (0.70, 0.97, 28, 40)),   # pale enough for ink to read on
]:
    for _n in _names:
        LOOKS[_n] = _look


def _noise(rng, size, cell, lo):
    w, h = size
    small = Image.new("L", (max(2, w // cell), max(2, h // cell)))
    small.putdata([rng.randint(lo, 255) for _ in range(small.width * small.height)])
    return small.resize(size, Image.BICUBIC)


def soot(ui, name):
    path = os.path.join(ui, name + ".png")
    im = Image.open(path)
    if im.info.get(MARK):
        return False
    keep, bright, depth, cell = LOOKS[name]
    rng = random.Random(zlib.crc32(name.encode()))
    im = im.convert("RGBA")
    alpha = im.getchannel("A")
    rgb = ImageEnhance.Brightness(ImageEnhance.Color(im.convert("RGB")).enhance(keep)).enhance(bright)
    grime = ImageChops.multiply(_noise(rng, im.size, cell, 255 - depth), _noise(rng, im.size, 3, 255 - depth // 2))
    rgb = ImageChops.multiply(rgb, Image.merge("RGB", (grime, grime, grime)))
    rgb.putalpha(alpha)
    info = PngInfo()
    info.add_text(MARK, "1")
    rgb.save(path, optimize=True, pnginfo=info)
    return True


def soot_all(ui, names=None):
    return [n for n in (names or LOOKS) if soot(ui, n)]


if __name__ == "__main__":
    repo = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    print("treated:", ", ".join(soot_all(os.path.join(repo, "assets", "ui"))) or "nothing new")
