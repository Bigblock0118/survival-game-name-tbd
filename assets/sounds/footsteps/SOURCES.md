# Footstep sound sources

Every file here is **generated** by `tools/audio/make_footsteps.py` (numpy, a fixed seed per file) from noise, grains and sine waves.
No recordings, samples or third-party sounds are used, so the files belong to the project with no licence terms to follow.
To change a sound, edit the script and run `python3 tools/audio/make_footsteps.py` from the repository root, then run `godot --headless --path . --import` to re-import.
They are first-draft placeholders; question 1300 asks whether to swap them for CC0 recordings like the animal sounds.

Each surface has three variants (`<surface>_1.wav` to `_3.wav`): a low thud (a sine falling in pitch, the foot meeting the ground) plus the ground's own sound.

| Surface | What it is | How it is made |
|---|---|---|
| `grass` | soft swish under a dull thud | mid-band noise with a slow attack and fine grain |
| `dirt` | dull thud | low thud, a little low-passed noise |
| `sand` | a soft, long crunch | broad noise broken into very fine grains, a weak thud |
| `gravel` | a crunch of stones | bright noise broken into many short clicks |
| `stone` | a hard tick | bright noise burst, short ringing tones |
| `snow` | a squeaky crunch | low-passed grainy noise with a faint high squeak |
| `wood` | a hollow knock | a high-pitched thud, two resonant tones |
| `soft` | leaf litter, mats and bedding: a rustle | quiet bright grainy noise |
| `wade` | a foot through shallow water | splash noise and a few rising bubbles |
| `swim` | an arm or leg stroke | a long slow wash |
