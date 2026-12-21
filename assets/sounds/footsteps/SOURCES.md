# Footstep sound sources

Player footsteps (asked for by Block, 2026-12-21).
Block chose free public-domain (CC0) recordings for them (question 1300), the same as the animal sounds (question 790), so every file here is cut from a CC0 recording on Freesound (freesound.org), listed below with the author's name.
CC0 needs no credit; the authors are listed anyway, with thanks, and so the source of every file can be checked.
The first draft's generated placeholders (`tools/audio/make_footsteps.py`) are gone from the game; the script stays for reference only.

Each surface has three variants (`<surface>_1.wav` to `_3.wav`), one footfall each, picked at random by `Footsteps`.
Steps are cut out of a walking recording by `tools/audio/cut_footsteps.py` (it finds the footfalls, keeps the clearest, takes out steady background hiss, trims, fades and levels them to the same loudness); swimming strokes are 1.6 s windows cut by `tools/audio/cut_recording.py`.
`sh tools/audio/build_footsteps.sh SRC_DIR` rebuilds every file here from the Freesound previews (the "Source file" names below, `.mp3`, the high-quality preview of each recording) in `SRC_DIR`.
Ice has no files of its own: it plays the stone ones at a higher pitch (`like` in `data/sound.json`).
The cuts were checked by their waveforms, not by ear, so a step that sounds wrong to Block's ear is worth a note (question 1430).

| Surface | Source file | Recording (Freesound) | Author | Licence | Cut |
|---|---|---|---|---|---|
| `grass` | `grass_a` | [Hiking Boot Footsteps on Grass](https://freesound.org/people/Fission9/sounds/521587/) | Fission9 | CC0 | `--count 3 --len 0.5` |
| `dirt` | `dirt_a` | [Soil Steps](https://freesound.org/people/Phil25/sounds/208102/) | Phil25 | CC0 | `--count 3 --len 0.5` |
| `sand` | `sand_a` | [sand_footsteps](https://freesound.org/people/RNAn_SoundDesign/sounds/725875/) | RNAn_SoundDesign | CC0 | `--count 3 --len 0.5` |
| `gravel` | `gravel_a` | [Hiking Boot Footsteps on Gravel](https://freesound.org/people/Fission9/sounds/521588/) | Fission9 | CC0 | `--count 3 --len 0.5` |
| `stone` | `stone_a` | [Hiking Boot Footsteps on Stone](https://freesound.org/people/Fission9/sounds/521590/) | Fission9 | CC0 | `--count 3 --len 0.5` |
| `snow` | `snow_a` | [Footsteps_Mountain_Boots_Snow_Walk_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/613849/) | Nox_Sound | CC0 | `--count 3 --len 0.5` |
| `wood` | `wood_a` | [Footsteps_Wood_Walk_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/543685/) | Nox_Sound | CC0 | `--count 3 --len 0.5` |
| `soft` (leaf litter, mats, bedding) | `soft_b` | [01-20 Footsteps, sneakers on dry leaves.wav](https://freesound.org/people/SpliceSound/sounds/218305/) | SpliceSound | CC0 | `--count 4 --len 0.5`, the first three in time order |
| `wade` (a foot through shallow water) | `wade_a` | [Splashing Footsteps Shallow Water](https://freesound.org/people/ChristopherJngs/sounds/861369/) | ChristopherJngs | CC0 | `--count 4 --len 0.5`, the 1st, 2nd and 4th |
| `swim_1`, `swim_2` | `swim_a` | [Water Splash](https://freesound.org/people/felix.blume/sounds/434978/) | felix.blume | CC0 | `--len 1.6 --rank 0` and `--rank 1 --hp 80 --lp 6000 --rms -21` |
| `swim_3` | `swim_b` | [POOL SWIMMING R-L](https://freesound.org/people/tbsounddesigns/sounds/530158/) | tbsounddesigns | CC0 | `--len 1.6 --rank 1 --hp 80 --lp 6000 --rms -21` |
