# Questions 1080 to 1089: a better club model and texture

Raised while recording Kyle's ask for a better club look (asked for by Kyle, 2026-12-20; branch `claude/project-thread-z2z3wi`).
The plan is under "A better club model and texture" in `docs/roadmap/art-and-textures.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1080. **What shape should the club be?**
     Options: (a) a branch with its root knob, thin grip swelling to a lumpy head about twice as wide (recommended: what a Stone Age club was, and what the old smooth model showed); (b) a carved club with a smooth even taper and a rounded head; (c) keep the straight rod and only change the texture.
     **Answered by Block (2026-12-21): (b), a carved club with a smooth even taper and a rounded head. NEEDS ART (voxel club in tools_voxel.py, preview to Block first).**
     **Preview shown to Block (2026-12-21, `club-tools/club_tools_v1.png` in the project files); he said OK ("those are good") and the models and icons are in (`tools/items/club_tools_voxel.py` wrote the `club`, `throwing_stick` and `wooden_mallet` entries of `assets/models/voxelized.json`; icons re-rendered with `tools/items/voxel_icons.py`).**
1081. **Should the grip keep its bark?**
     Options: (a) bark on the grip, peeled wood on the head (recommended: reads as a branch and shows which end you hold); (b) peeled all over; (c) bark all over.
     **Answered by Block (2026-12-21): (a), bark on the grip and peeled wood on the head (shown with the carved club shape of 1080, so the bark grip is a texture detail on the smooth carved club). NEEDS ART with 1080.**
1082. **Should the club's colours follow the wood it is made from?** Right now every club is drawn in the same oak tones, whatever wood it was made from.
     Options: (a) one look for now (recommended: simplest, and most clubs are oak); (b) tint it by its wood, like other wooden items would need too.
     **Answered by Block (2026-12-21): (a), one look for now (oak tones whatever the wood).**
1083. **Should the throwing stick and the mallet get the same pass?** They come from the same generator (`tools_voxel.py`); the throwing stick is one flat tone, the mallet has five.
     Options: (a) club only for now (recommended: what was asked); (b) all three together, so they match.
     **Answered by Block (2026-12-21): (b), all three together (club, throwing stick, mallet) so they match. NEEDS ART with previews.**
