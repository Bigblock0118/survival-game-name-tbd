# Squid, octopus and eel runs

Part 4 of Kyle's sea animals (asked for by Kyle, 2026-12-24: "Squid and octopus: in deeper rocky water, with ink and meat" and "Eels: move between the rivers and the sea, and are a classic food for trapping").
All of it is a first draft, and every number is a draft until a playtest.

## Squid and octopus

- The veined squid (`veined_squid`) is the long-finned squid of the North Sea and Atlantic coasts.
  It swims in small schools of four to six (`school`) in the sea only, from late spring to autumn (`months` `{"sea": [2, 8]}`), at least 3 m deep (`depth_m`), and is out hunting from dusk to dawn (`active` [19, 6]).
- The curled octopus (`curled_octopus`) is the octopus of the cold north-west European coasts.
  It lives alone on the bed (`bottom`) among rock and gravel (`beds`), at least 1.5 m deep, and is out at night.
- Both are hunted and cleaned like fish: a carcass gives raw fish meat (`fish_raw`) and a sac of ink (`squid_ink`).
- Both bolt when startled; a species with `inks` leaves a cloud of ink where it turned to flee.
  The cloud is drawn by `InkClouds` (`scripts/entities/ink_clouds.gd`, in `WorldStart.surroundings`): it looks at inking animals within 40 m of the player four times a second, and when one turns to flee it leaves five dark boxes that swell and shrink away over six seconds.
  It is visual only and reads only entity state, so it works the same on co-op clients; one shared mesh and material, at most six clouds at once.
- Squid ink is a paint (`paint` on the item in `data/items.json`): sepia, a brown-black water paint that fades in about eight days and washes off in rain, like Block's other water paints (`docs/design/paint.md`).
- Models: the squid's mantle and fins are its tail and its arms its head (fish gait), drawn in its own coat (`surface.coat_veined_squid`); the octopus's eight arms are its legs, turned outward on inner pivots so the crab gait walks them (`surface.coat_curled_octopus`).
  The art is made by `tools/items/squid_art.py`, which also writes the ink pool lying on the ground (`assets/models/voxel_items_squid.json`, `VoxelItems`) and its icon.

## The eels' run

- A species may name a `fish_run` (`FishRuns`, `scripts/gameplay/fish_runs.gd`): a time of year when far more of it is on the move in fresh water.
- The eel's run is the silver eels heading down the rivers to the sea in autumn (`months` [6, 8]), most of all on dark, moonless nights, when people set their eel traps and weirs across the rivers.
- In its run up to three times as many eels are near a player (`max_near_mult`, read by `Animals.max_near_now`) and fish traps catch eels up to three times as often (`trap_mult`, read by `Traps.step`).
  Both are at full on nights darker than `dark_moon` (`SkyLight.moon_lit`), and at `bright_share` (0.4) of the extra under a brighter moon.
- Eels already live in both fresh water and the sea (`waters` `both`).
- The key is `fish_run`, not `run`, because a species' `run` is its running speed.

## Not built yet

- Open questions 5120 to 5125 in `docs/questions/q5120-squid-octopus-eels.md`.
