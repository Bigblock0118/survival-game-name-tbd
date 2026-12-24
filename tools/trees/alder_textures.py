#!/usr/bin/env python3
"""Alder's tree textures (the floodplain's carr; Block's biome list, number 6).

Made from the elm's as a base, recoloured toward black alder:
- bark: dark grey-brown, fissured into small squarish plates (elm's fissures,
  darker and greyer);
- leaves and leaf cards: a darker, glossier green than elm, round leaves;
- end grain: alder's cut wood turns orange-red in the air, so its end grain
  is a pale orange with a darker heart.

Run from the repository root: python3 tools/trees/alder_textures.py
then `godot --headless --path . --import`.
"""
from PIL import Image, ImageEnhance

SRC = "assets/textures/entities/"


def tint(im, rgb, keep=0.35):
    """Keep `keep` of each pixel's own colour, the rest its brightness times rgb."""
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            l = (p[0] * 0.3 + p[1] * 0.59 + p[2] * 0.11) / 255.0
            c = tuple(int(min(255, (p[i] * keep + l * rgb[i] * 255 * (1 - keep)))) for i in range(3))
            px[x, y] = c + tuple(p[3:])
    return im


def main():
    bark = Image.open(SRC + "bark_elm.png").convert("RGB")
    bark = ImageEnhance.Contrast(bark).enhance(1.15)
    bark = tint(bark, (0.78, 0.72, 0.68), keep=0.25)
    bark = ImageEnhance.Brightness(bark).enhance(0.8)
    bark.save(SRC + "bark_alder.png")

    leaves = Image.open(SRC + "leaves_elm.png").convert("RGB")
    leaves = tint(leaves, (0.62, 0.92, 0.5), keep=0.3)
    leaves = ImageEnhance.Brightness(leaves).enhance(0.82)
    leaves = ImageEnhance.Contrast(leaves).enhance(1.12)
    leaves.save(SRC + "leaves_alder.png")

    card = Image.open(SRC + "card_elm.png").convert("RGBA")
    a = card.getchannel("A")
    rgb = tint(card.convert("RGB"), (0.62, 0.92, 0.5), keep=0.3)
    rgb = ImageEnhance.Brightness(rgb).enhance(0.82)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.12)
    rgb.putalpha(a)
    rgb.save(SRC + "card_alder.png")

    end = Image.open(SRC + "endgrain_elm.png").convert("RGB")
    end = tint(end, (1.25, 0.78, 0.5), keep=0.2)
    end.save(SRC + "endgrain_alder.png")


if __name__ == "__main__":
    main()
