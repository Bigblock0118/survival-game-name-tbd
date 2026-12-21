# Footsteps (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- Footsteps (asked for by Block, 2026-12-21; first draft): `Footsteps` (`scripts/audio/footsteps.gd`), a child of `Ambience`, makes a sound for every step a player takes and a heavier one when they land from a fall.
  It plays on its own `Footsteps` bus (`GameSettings.BUS_FOOTSTEPS`), so Options, Sound, Footsteps (and Master) set its volume, apart from swings and hits on the Effects bus (decided by Block, question 1301).
  A cave's echo rings on the Footsteps bus too (`Ambience.apply_echo`).
- Client side only, like `Ambience` and `AnimalSounds`: it reads the positions the authority holds for every player (a co-op client's replica too, so other players' steps are heard) and never changes them.
  So there is no `request_*`, no entry in `ReplicaAuthority.FORWARDED` and nothing saved.
  Your own steps sound at your feet; other players' within `hear_m` (32 m), falling off from `remote_unit_m`, and shown in the sound captions as "Footsteps" (never your own).
- When a step sounds: each frame it measures each player's flat speed from how far they moved (smoothed over `smooth_s`), and a step sounds each time they have covered their gait's `stride_m` on the ground.
  The gait (`Footsteps.gait_of`): nothing under `min_mps`; `sneak` while the sneak key is held (`players[pid]["sneak"]`, which the authority already shares); `sprint` from `sprint_mps` (5.6 m/s); otherwise `walk`.
  Strides are 1.1 m sneaking, 1.9 m walking and 2.5 m sprinting, so steps come quicker the faster you go and stop when you stop.
  Sneak steps are 14 dB quieter than a walk and a sprint's 3 dB louder.
  The first step after standing still comes 60% of a stride into the walk.
  Sleepers, players in the air (jumping, flying) and a jump of more than `teleport_m` in one frame (a respawn) make no step.
- Landing: airborne for `land.air_s` (0.15 s) and fallen `land.min_fall_m` (0.45 m) or more, the landing is a step of the surface's sound, louder and lower the further the fall (full at `full_fall_m`, 3 m).
- What it sounds like (`Footsteps.surface_for`): ice (a frozen pond that holds you, `Ice.holds`), then wading (feet in water: `Swimming.surface_at`), then lying snow (`Snow.lying_cm` from `show_cm`), then the block under the feet.
  `Footsteps.ground_at` reads the micro cell just under the feet (0.03 m below) and counts solid cells and shapes (reed mats, bedding, paving, slabs, posts); it never loads a chunk (an unloaded one is "unknown" and makes no step).
  A block type maps to a surface by the first rule in `data/sound.json` "footsteps" "blocks" with a token in its name: soft (leaf bedding, mats, blankets, boughs, thatch), wood (beams, rafters, planks, hurdles, log and bark pieces, poles, posts, doors, fences, beaver dams, chimneys), gravel (gravel and every rubble), stone (rocks, ore, paving, slabs, dry stone, cave formations), sand, grass (grass, sod, trodden grass) and dirt (everything else earthy, and the default).
  A smoke check proves every block type resolves to a known surface; a new block type that should sound different needs a token in that table.
  Swimming (not standing on anything, in water) makes a slow stroke every `swim.stride_m`.
- Files: `assets/sounds/footsteps/<surface>_1` to `_3` (three variants per surface, picked at random and never the same twice running, pitch jittered by 6%).
  They are free public-domain (CC0) recordings from Freesound (question 1300, decided by Block, 2026-12-21; the first draft's were generated): one footfall each, cut out of a walking recording by `tools/audio/cut_footsteps.py` (it finds the footfalls, keeps the clearest, gates out steady hiss, trims, fades and levels them to one loudness), swimming strokes by `tools/audio/cut_recording.py`.
  `assets/sounds/footsteps/SOURCES.md` lists every recording with its author and cut, and `sh tools/audio/build_footsteps.sh SRC_DIR` rebuilds the files from the Freesound previews.
  Ice borrows stone's files at a higher pitch (`like`).
  `tools/audio/make_footsteps.py`, which made the first draft, is kept for reference only.
- `Footsteps.validate` checks the section at startup (`GameData`): strides above zero, every surface and rule known, every file present.
  Checks in `tests/smoke_footsteps.gd`.
- Cost: one micro-cell read, one water read and a few multiplications per player within `hear_m` per frame (shown as "footsteps" in the F10 report).
- Decided by Block (2026-12-21), questions 1302 to 1305: animals never hear steps, footwear and load change nothing until boots exist, wet ground and seasons change nothing, and walls don't muffle other players' steps (all kept as built).
  Not built, so on purpose: animals hearing steps, footwear and load, wet ground and seasonal leaves, walls muffling other players' steps.
