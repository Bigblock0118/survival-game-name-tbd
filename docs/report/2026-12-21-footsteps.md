# Player footsteps (2026-12-21)

Asked for by Block (2026-12-21: "can we add footstep noises to the player").
Branch `claude/project-thread-t04bn2`, draft pull request.

- What the player hears: a step as they walk, by what is under their feet: grass swishes, dirt thuds, sand, gravel and snow crunch, wood knocks, stone and ice ring, reed mats and leaf litter rustle softly, shallow water splashes, swimming makes slow strokes.
  A sneak is quiet and its steps are close together, a sprint is louder with longer strides, and a fall of about half a metre or more lands with a heavier thud (louder and lower the further it fell).
  In co-op other players' steps are heard too, falling off with distance, and shown in the sound captions as "Footsteps".
- How it works: `Footsteps` (`scripts/audio/footsteps.gd`), a child of `Ambience` on the Effects bus, reads each player's position from the authority (the replica's on a client) and sounds a step each time a gait's stride has been covered on the ground.
  Nothing is sent, saved or requested, so no `ReplicaAuthority` change was needed.
  The block under the feet becomes a surface by token rules in `data/sound.json` "footsteps"; a smoke check makes sure every block type has one.
- Sounds: 30 generated files (10 surfaces x 3 variants) from `tools/audio/make_footsteps.py`, with `assets/sounds/footsteps/SOURCES.md`.
  They are placeholders: question 1300 asks whether to swap them for CC0 recordings like the animal sounds.
- Guide: a "Footsteps" paragraph in the Animals page, under Sneaking.
- Tests: `tests/smoke_footsteps.gd` (data and files, every block type resolves, surface rules, gaits and loudness, ground under the feet including a mat, an unloaded chunk never loads, steps counted over 20 m walking, sprinting and sneaking, silence standing, asleep and in the air, landing, respawn jump, remote caption, Ambience wiring).
- Left (questions 1300 to 1305): recordings, an own slider, animals hearing steps, footwear and load, wet ground and leaf seasons, walls muffling other players' steps.
  The sounds have only been checked by the tests, not by ear.
