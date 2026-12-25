"""Build the recorded animal sounds from their catalogue (Kyle, 2026-12-24).

    python3 tools/audio/build_animals.py [--only SOUND,SOUND] [--cache DIR]

Reads tools/audio/animal_clips.json: for each sound (the names in
data/sound.json "animals" "sounds") the four clips it picks from, each a
Freesound recording (its id, author, title, licence and preview link) and
the cut_recording.py settings that cut the clip out of it. Downloads each
recording's preview once into the cache (default /tmp/animal_sound_cache),
cuts it with tools/audio/cut_recording.py, encodes it as Ogg Vorbis
(22 050 Hz mono, quality 3: a few kB a second) to
assets/sounds/animals/<sound>_<n>.ogg, and writes the table of sources in
assets/sounds/animals/SOURCES.md between its BEGIN and END marks.

Only recordings whose licence lets the game use and share them are listed:
CC0 (public domain), or CC-BY with the author credited in SOURCES.md.
Needs numpy and ffmpeg (with libvorbis)."""
import argparse, json, os, shlex, subprocess, sys, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "assets", "sounds", "animals")
OK_LICENCES = ("CC0", "CC-BY")

ap = argparse.ArgumentParser()
ap.add_argument("--only", default="")
ap.add_argument("--cache", default="/tmp/animal_sound_cache")
ap.add_argument("--table-only", action="store_true")
a = ap.parse_args()
cat = json.load(open(os.path.join(HERE, "animal_clips.json")))
sounds = {k: v for k, v in cat.items() if not k.startswith("_")}
only = [s for s in a.only.split(",") if s]
os.makedirs(a.cache, exist_ok=True)


def fetch(clip):
    path = os.path.join(a.cache, "%s.mp3" % clip["id"])
    if not os.path.exists(path):
        req = urllib.request.Request(clip["preview"], headers={"User-Agent": "Mozilla/5.0"})
        data = urllib.request.urlopen(req, timeout=60).read()
        open(path, "wb").write(data)
    return path


for name, clips in sounds.items():
    if a.table_only or (only and name not in only):
        continue
    for n, clip in enumerate(clips, 1):
        if clip["licence"] not in OK_LICENCES:
            sys.exit("%s %d: licence %s is not allowed" % (name, n, clip["licence"]))
        src = fetch(clip)
        wav = os.path.join(a.cache, "%s_%d.wav" % (name, n))
        subprocess.run([sys.executable, os.path.join(HERE, "cut_recording.py"), src, wav] + shlex.split(clip["cut"]), check=True)
        ogg = os.path.join(OUT, "%s_%d.ogg" % (name, n))
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-ac", "1", "-ar", "22050",
            "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", ogg], check=True)
        print("%-22s %6.1f kB  %s" % (os.path.basename(ogg), os.path.getsize(ogg) / 1000.0, clip["title"][:60]))

rows = ["| File | Recording (Freesound) | Author | Licence | Cut |", "|---|---|---|---|---|"]
for name, clips in sorted(sounds.items()):
    for n, clip in enumerate(clips, 1):
        title = clip["title"].replace("|", "/")
        rows.append("| `%s_%d.ogg` | [%s](https://freesound.org/people/%s/sounds/%s/) | %s | %s | `%s` |" % (
            name, n, title, clip["author"], clip["id"], clip["author"], clip["licence"], clip["cut"]))
src_md = os.path.join(OUT, "SOURCES.md")
text = open(src_md).read()
b, e = "<!-- BEGIN recorded clips (tools/audio/build_animals.py) -->", "<!-- END recorded clips -->"
head, rest = text.split(b, 1)
tail = rest.split(e, 1)[1]
open(src_md, "w").write(head + b + "\n" + "\n".join(rows) + "\n" + e + tail)
