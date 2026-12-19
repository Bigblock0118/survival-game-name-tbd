# Cave sounds (2026-12-18)

Asked for by Block (2026-12-18), on branch `claude/project-thread-lkugvp`.

## What the player hears

- Walking into a cave, the wind, rain, rain on a roof, leaves, birds, owls and thunder fall away; deep in they keep only a little of their level.
- A low still-air hum fills the cave.
- Water drips from the roof at up to three places near the player, each at its own steady pace, so a cave has a rhythm; dripping quickens after rain.
- Near a cave pool some drips fall into the water with a deeper, longer plink.
- The cave rings: a reverb on the Effects and Ambient buses, so swings, hits and the cave's own sounds echo, longer and louder in a big chamber than in a tight passage.
- Sound captions add "Water dripping" and "Still cave air"; the field guide's caves page has a paragraph on cave sounds.

## How it works

- `Ambience` (`scripts/audio/ambience.gd`) takes how deep in a cave the ear is from the daylight share that drives the darkness (`Caves.eye_sky`; `main` hands it over so it is worked out once).
- Drip spots (`Ambience.drip_spot`) are floors with rock overhead a few metres away, or a cave pool's surface (`Caves.pool_at`); the echo comes from 9 probe rays measuring how open the space is (`room_m`, `echo_for`, `apply_echo`).
- New sounds `cave_air`, `drip_1` to `drip_3` and `drip_pool` are made by `tools/audio/make_ambient.py` with their own seeds; every older sound file is byte-identical.
- Numbers in `data/sound.json` "cave", validated by `GameData`.
- No save change.

## Tests

- New smoke step `smoke_cave_sound` (`tests/smoke_cave_sound.gd`): files load, the sky's sounds fade underground, drips and still air deep in, fewer drips at a mouth, bigger chambers echo more, drips land under rock near the player, drips into a nearby pool, a real deep cave is heard as a cave and the hill above is not, and the echo reverb switches on, off and is reused.

## Left

- Block answered question 710 (deep mines sound like caves: yes) and 711 (keep the echo subtle).
- Block found the first drip sounds unconvincing; they were remade from van den Doel's bubble model, and the still-air loop was turned down to a very low level (-26 dB).
- Bat squeaks come with bat roosts, once bats exist.
