"""Copy an Ogg video keeping only its Theora stream (drops the Vorbis sound).

Godot's Movie Maker always writes a Vorbis track into an .ogv, even a silent
one, and a looped sound track once made Godot hang opening the title video
(docs/design/start-menu.md), so the title loop ships with video only.
Whole Ogg pages are copied untouched, so their checksums stay valid.

    python tools/ui/ogg_video_only.py in.ogv assets/ui/title.ogv
"""
import struct
import sys


def pages(data):
    i = 0
    while i < len(data):
        if data[i:i + 4] != b"OggS":
            raise ValueError("not an Ogg page at byte %d" % i)
        nseg = data[i + 26]
        body_at = i + 27 + nseg
        end = body_at + sum(data[i + 27:body_at])
        serial = struct.unpack("<I", data[i + 14:i + 18])[0]
        yield serial, data[i + 5], data[body_at:end], data[i:end]
        i = end


def main(src, dst):
    data = open(src, "rb").read()
    all_pages = list(pages(data))
    theora = [s for s, flags, body, _ in all_pages if flags & 2 and body[:7] == b"\x80theora"]
    if len(theora) != 1:
        raise SystemExit("expected one Theora stream, found %d" % len(theora))
    kept = [raw for s, _, _, raw in all_pages if s == theora[0]]
    open(dst, "wb").write(b"".join(kept))
    print("kept %d of %d pages, %d bytes" % (len(kept), len(all_pages), sum(len(k) for k in kept)))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
