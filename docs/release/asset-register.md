# Asset register

This is the short public list of what ships in the game build and under which licence.
How the rest was made, who made it and under which terms is kept privately by the developers, by their decision of 2026-12-26 (Block: the public repository should carry as little as possible).
Counts are files in git.

## 1. Third-party material (licensed)

All of it is CC0 (public domain) or an open font licence.
CC0 needs no credit, and the authors are listed anyway.

| Group | Files | Source | Licence | Recorded in |
|---|---|---|---|---|
| Background music | 12 `.ogg` in `assets/music/` | OpenGameArt: TinyWorlds, HaelDB, wipics, yd, cynicmusic (2), Écrivain, Trex0n, Yoiyami, Tsorthan Grove, pauliuw, Bobjt. Re-encoded and levelled by us. | CC0 | `assets/music/SOURCES.md`, `data/sound.json` "music" |
| Animal calls, alarms and footsteps | 47 `.wav` in `assets/sounds/animals/` | Freesound recordings, cut by `tools/audio/cut_recording.py`; one author or recording per row | CC0 | `assets/sounds/animals/SOURCES.md` (every row names the recording, author and cut) |
| Player footsteps and swimming | 27 `.wav` (9 surfaces x 3 variants) + 3 swim strokes in `assets/sounds/footsteps/` | Freesound: Fission9, Phil25, RNAn_SoundDesign, Nox_Sound, SpliceSound, ChristopherJngs, felix.blume, tbsounddesigns | CC0 | `assets/sounds/footsteps/SOURCES.md` |
| Thunder | 4 `.wav` in `assets/sounds/ambient/` | Freesound: Dave Welsh, roboroo, saha213131, elmoustachio | CC0 | `assets/sounds/ambient/SOURCES.md` |
| Font: Open Sans (regular, bold) | 2 `.ttf` | Google's Open Sans | Apache 2.0 (`assets/fonts/Apache-2.0.txt`, `OpenSans_NOTICE.txt`) | `assets/ui/SOURCES.md` |
| Font: Merriweather (regular, bold) | 2 `.ttf` | Merriweather | SIL Open Font License (`assets/fonts/OFL.txt`) | `assets/ui/SOURCES.md` |

Notes:
- The Freesound licence of each recording was read from its own page by the agent that added it (pull requests 265, 359 and 563; the animal clips' pull request 785 says the same).
  A spot check of a few pages before release is cheap and worth doing.
- The Apache 2.0 and OFL texts are in the repository.
  Steam builds should ship those licence texts with the game (a `licences` or credits screen is the usual place; none exists yet).
- Open pull request 785 (Kyle) replaces the 43 animal WAVs with 138 Ogg clips cut from 115 more Freesound recordings, all stated to be CC0, with its own table in `SOURCES.md`.
  It also asks (question 4800) whether credited CC-BY recordings may fill the gaps.
  Nothing CC-BY is on `main` today, and this register must be updated if that question is answered yes.

## 2. Made with AI assistants

The game's code, art, text and animation were made with AI assistants under the developers' direction.
The music, recorded sounds and fonts in section 1 are not: they are other people's licensed work.
The developers keep the detailed records privately.

- [Bronze and iron drive pieces](provenance/2026-12-28-drive-tiers.md) (icons and voxel models). Third-party material: none.
- [Copper bead necklace](provenance/2026-12-28-copper-necklace.md) (icon, dropped model and worn geometry). Third-party material: none.
- [Drinking horn](provenance/2026-12-29-drinking-horn.md) (icon and voxel model). Third-party material: none.
- [Weathered limestone](provenance/2026-12-28-weathered-limestone.md) (four block textures). Original procedural art. Third-party material: none.

## 3. Not part of the game

`docs/concepts/`, `docs/previews/`, `docs/benchmarks/` and `docs/promotion/` are not in the game build.

## 4. Checks before release

1. Ship the Apache 2.0 and OFL texts and a short credits screen (fonts; CC0 authors are optional but already collected).
2. Re-run the sound counts after any pull request that changes `assets/sounds/`.
3. Keep this file and the Steam disclosure draft in step with the private records before each release build.
