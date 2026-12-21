#!/bin/sh
# Rebuild assets/sounds/footsteps/*.wav from the Freesound CC0 recordings listed in
# assets/sounds/footsteps/SOURCES.md (footsteps, 2026-12-21).
#   sh tools/audio/build_footsteps.sh SRC_DIR
# SRC_DIR holds the high-quality previews from Freesound, named as in SOURCES.md's
# "Source file" column (grass_a.mp3 and so on). Needs python3, numpy and ffmpeg.
set -e
S=${1:?usage: build_footsteps.sh SRC_DIR}
F=assets/sounds/footsteps
C="python3 tools/audio/cut_footsteps.py"
T=$(mktemp -d)
$C $S/grass_a.mp3 $F/grass --count 3 --len 0.5
$C $S/dirt_a.mp3 $F/dirt --count 3 --len 0.5
$C $S/sand_a.mp3 $F/sand --count 3 --len 0.5
$C $S/gravel_a.mp3 $F/gravel --count 3 --len 0.5
$C $S/stone_a.mp3 $F/stone --count 3 --len 0.5
$C $S/snow_a.mp3 $F/snow --count 3 --len 0.5
$C $S/wood_a.mp3 $F/wood --count 3 --len 0.5
# leaf litter: the first three steps (in time order) of the four best
$C $S/soft_b.mp3 $T/soft --count 4 --len 0.5 > /dev/null
cp $T/soft_1.wav $F/soft_1.wav; cp $T/soft_2.wav $F/soft_2.wav; cp $T/soft_3.wav $F/soft_3.wav
# a foot through water: the 1st, 2nd and 4th of the four best (the 3rd is mostly a quiet wash)
$C $S/wade_a.mp3 $T/wade --count 4 --len 0.5 > /dev/null
cp $T/wade_1.wav $F/wade_1.wav; cp $T/wade_2.wav $F/wade_2.wav; cp $T/wade_4.wav $F/wade_3.wav
# swimming strokes: 1.6 s windows of splashing
python3 tools/audio/cut_recording.py $S/swim_a.mp3 $F/swim_1.wav --len 1.6 --rank 0 --hp 80 --lp 6000 --rms -21
python3 tools/audio/cut_recording.py $S/swim_a.mp3 $F/swim_2.wav --len 1.6 --rank 1 --hp 80 --lp 6000 --rms -21
python3 tools/audio/cut_recording.py $S/swim_b.mp3 $F/swim_3.wav --len 1.6 --rank 1 --hp 80 --lp 6000 --rms -21
rm -r $T
