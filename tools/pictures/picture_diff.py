#!/usr/bin/env python3
"""Compare two pictures pixel by pixel.

For a change that should leave a picture alone (a draw call or memory pass, a
refactor of a mesh builder) or change only part of it: render the same shot
before and after, then run this on the two files.

    python3 tools/pictures/picture_diff.py before.png after.png
    python3 tools/pictures/picture_diff.py before.png after.png --out diff.png --tolerance 2

It prints how many pixels differ, the largest difference in any colour channel
and the box that holds every differing pixel, and exits 0 when the pictures
match within the tolerance and 1 when they don't (2 for a file it can't read
or two pictures of different sizes).  --out writes the second picture dimmed,
with every differing pixel in red, so a person can see where the change is.

Needs Pillow, like the art generators under tools/.
"""

import argparse
import sys

from PIL import Image, ImageChops


def _load(path):
    try:
        with Image.open(path) as im:
            return im.convert("RGBA")
    except OSError as err:
        print(f"picture_diff: can't read {path}: {err}", file=sys.stderr)
        sys.exit(2)


def compare(a, b, tolerance):
    """Returns the count of pixels over the tolerance, the largest channel
    difference, the box holding those pixels (or None) and their mask."""
    diff = ImageChops.difference(a, b)
    # The largest difference of the four channels, as one grey picture.
    r, g, bl, al = diff.split()
    worst = ImageChops.lighter(ImageChops.lighter(r, g), ImageChops.lighter(bl, al))
    largest = worst.getextrema()[1]
    over = worst.point(lambda v: 255 if v > tolerance else 0)
    count = over.histogram()[255]
    return count, largest, over.getbbox(), over


def main():
    parser = argparse.ArgumentParser(description="Compare two pictures pixel by pixel.")
    parser.add_argument("before")
    parser.add_argument("after")
    parser.add_argument("--tolerance", type=int, default=0,
            help="a channel may differ by this much (0 to 255) and still count as the same; default 0")
    parser.add_argument("--out", help="write a picture that marks every differing pixel in red")
    args = parser.parse_args()
    if not 0 <= args.tolerance <= 255:
        parser.error("--tolerance is 0 to 255")

    a = _load(args.before)
    b = _load(args.after)
    if a.size != b.size:
        print(f"picture_diff: sizes differ: {a.size[0]}x{a.size[1]} and {b.size[0]}x{b.size[1]}")
        return 2

    count, largest, box, over = compare(a, b, args.tolerance)
    total = a.size[0] * a.size[1]
    print(f"size: {a.size[0]}x{a.size[1]} ({total} pixels)")
    print(f"largest channel difference: {largest}")
    print(f"pixels over tolerance {args.tolerance}: {count} ({100.0 * count / total:.3f}%)")
    if box:
        print(f"box holding them: x {box[0]} to {box[2] - 1}, y {box[1]} to {box[3] - 1}")
    if args.out:
        dim = Image.blend(b.convert("RGB"), Image.new("RGB", b.size, (0, 0, 0)), 0.6)
        dim.paste((255, 0, 0), mask=over)
        dim.save(args.out)
        print(f"wrote {args.out}")
    print("same" if count == 0 else "different")
    return 0 if count == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
