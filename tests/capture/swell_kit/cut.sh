#!/bin/bash
# cut.sh CLIPS_DIR OUT.mp4 : run from the kit folder; CLIPS_DIR holds one folder of frames per shot
D="$1"; I=(); for s in calm tide_in swell_e storm_e rocks_out islets_out; do I+=(-framerate 24 -i "$D/$s/${s}_%04d.jpg"); done
"${FFMPEG:-ffmpeg}" -v error -stats -y "${I[@]}" -loop 1 -framerate 24 -t 3 -i logo.png -i sound.wav -filter_complex_script graph.txt -map "[v]" -map 7:a -c:v libx264 -preset medium -crf 17 -profile:v high -r 24 -colorspace bt709 -color_primaries bt709 -color_trc bt709 -color_range tv -c:a aac -b:a 256k -ar 48000 -movflags +faststart -shortest "$2"
