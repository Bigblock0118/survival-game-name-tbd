# Ambient sound sources

Every file here is **generated** by `tools/audio/make_ambient.py` (numpy, fixed
seed) from noise and sine waves. No recordings, samples or third-party sounds
are used, so the files belong to the project with no licence terms to follow.
To change a sound, edit the script and run `python3 tools/audio/make_ambient.py`
from the repository root, then open the project in Godot (or run
`godot --headless --path . --import`) to re-import.

| File | What it is | How it is made |
|---|---|---|
| `wind.wav` | 16 s loop | low and high bands of shaped noise with slow periodic gusts and a faint whistle |
| `stream.wav` | 10 s loop | band-passed noise plus a few hundred short rising sine "bubbles" |
| `pond.wav` | 12 s loop | low noise in slow swells (lapping) and a few soft plops |
| `fire.wav` | 8 s loop | low brown-noise roar, a little hiss, clustered noise clicks (crackles) and soft pops |
| `bird_trill.wav` | call | a descending trill of short frequency sweeps with a flourish (finch-like) |
| `bird_tweets.wav` | call | three bright falling "tsip" notes |
| `bird_warble.wav` | call | five fluting notes with vibrato (thrush-like) |
| `bird_whistle.wav` | call | a clear two-note whistle |
| `bird_chatter.wav` | call | fast scratchy chatter (wren or tit scolding) |
| `bird_coo.wav` | call | a soft four-note coo (pigeon-like) |
| `owl_short.wav` | call | two hoots |
| `owl_long.wav` | call | hoot, pause, then a long quavering hoot (tawny-owl-like) |
| `rain.wav` | 12 s loop | broad shaped-noise hiss, a soft low wash, many tiny noise ticks (drops) and a few short falling sine "drips" on leaves (its own seed, made last) |

Loops are seamless: the noise is shaped in the frequency domain (circular) and
every swell, bubble and crackle wraps round the loop's end. Loop points are
set when the sound is loaded (`Ambience.load_sound`).
