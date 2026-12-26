# Sea animals (current design)

Asked for by Kyle (2026-12-24): seals, otters, porpoises and dolphins, whales seen far out and washing up on the shore, basking sharks, jellyfish, squid and octopus, eels between the rivers and the sea; then sea animals that hurt you and sea food that poisons you.
They come in five pull requests (`docs/roadmap/ocean-and-coasts.md`, stage 5); this file has what is built.
This is a first draft built on the sea and sea life (`docs/design/sea.md`, `docs/design/sea-life.md`).
When a branch changes this system, it updates this file in the same pull request.

## Out at sea (pull request 776)

- Four species in `data/animals.json`, all `waters` `sea`:
  - Harbour porpoise: twos and threes in water at least 3 m deep, 40 hit points.
  - White-beaked dolphin: pods of four to seven in water at least 10 m deep (4 m where the sea isn't that deep, `shallow_sea_m`), a third as often as a porpoise (`spawn_chance`), 80 hit points.
  - Basking shark: one, at the surface in water at least 5 m deep (3 m in a shallow sea), slow and hard to kill (300 hit points), only from late spring to early autumn.
  - Minke whale: `spawns` false, so it is never spawned near a player; it is seen far out (`WhaleSightings`) and found washed up (`Strandings`).
- `surfaces` {`every_s` [min, max], `up_s`}: the porpoise and dolphin keep to their swimming depth and come up every so often (each its own interval, from its id) with back and fin out of the water (`SeaSurfacing.step`, called from `Animals.step`; it only sets the height, from the game clock, so a save or a co-op client sees the same roll).
- `months` {"sea": [from, to]} on a species of the sea alone, the river fish's form (`FishWaters.suits` and `in_months`): it is about only in those months, counted from early spring as 0 and wrapping past the year's end, also checked in `Animals.night_on_day`; the basking shark from month 2 to 6.
- `cruises` {"under_m", "leg_m"} on a sea swimmer (the basking shark; Kyle, 2026-12-26: "basking shark is just sitting at the top of the water"): `SeaSurfacing.cruise_y` keeps its middle `under_m` (0.75 m) under the surface every step, so it follows the tide and only its dorsal fin and the tip of its tail show; it swims on in legs of `leg_m` (12 to 30 m) with no rest between, and `EntityViews` lifts it with the waves (`SeaWaves.height`).
  Before, its height was set only when it spawned, so a falling tide left it sitting above the water, where it could not move.
- Carcasses: a porpoise gives 3 blubber, 6 meat, 4 bone and a sinew; a dolphin 5 blubber, 12 meat, 6 bone, 2 sinew; a basking shark 4 shark liver and 20 raw fish; a stranded minke whale 20 blubber, 32 meat, 12 bone and 4 sinew in five steps (flense the blubber twice, cut the meat twice, take the bones).
- Blubber is food (160 kcal) and lamp fuel; shark liver is lamp fuel; both are in the fat lamp's and clay lamp's `fuels`.
- Models: `AnimalModels._cetacean` (one body plan for porpoise, dolphin and minke: dark back over a pale belly, flippers, dorsal fin, flukes on a tail pivot that beat up and down, the rig's `fluke` gait) and `_basking_shark`; coats and the two items' icons and ground models from `tools/items/sea_animal_art.py`.
  The stranded whale lies belly down (`LIE_FLAT`).
- Sounds: stand-in fish splashes in `data/sound.json` until the real animal sounds work replaces them.

### Whales seen far out

- `WhaleSightings` (`scripts/world/whale_sightings.gd`, added in `WorldStart.surroundings`) is a view only: no entity, nothing saved, nothing sent in co-op.
- Now and then (`gap_s`), when there is sea at least `open_m` from the shore within `dist_m` (90 to 220 m) of the player, a whale swims by: it comes up three to six times, every 9 to 14 s, a long dark back rolling through the surface in an arc with a small fin near its tail and a blow of spray, then it dives and is gone.
  Three of four are minke whales (7.5 m, a small blow); the rest fin whales (18 m, a tall blow).
- It reads only the sea's place from the seed (`Sea.shore_dist`) and the tide, never blocks.

### Whales washed up

- `Strandings` (`scripts/gameplay/strandings.gd`, host only, from `GameAuthority.tick`): once each game day, for each player within `sea_within_m` of the sea, a roll of `chance_per_day` (0.2%), or `after_storm_chance` (2%) when the day before had a thunderstorm (`Weather.storminess`) or a gale (`Wind` mean of `gale_ms` or more) at any two-hourly sample (asked for by Kyle, 2026-12-24: whales wash up after storms).
- `CarcassGulls` (`scripts/gameplay/carcass_gulls.gd`; asked for by Kyle, 2026-12-26: "dead wails should bring in meat eating birds like seaguls"): a stranded whale brings a flock of 6 to 10 herring gulls (`strandings.gulls` `count`, fixed by its id), put down 2.5 to 8 m round it as it washes up.
  They wander and peck within `stay_m` (8 m) of it, scatter from a player like any gull and come back when the scare is over; the carcass reads "picked at by a herring gull".
  The population pass (`Animals.queue_population`) tops the flock up while a player is near and sends the gulls off once the carcass is cut up or gone; they carry `carcass_of` and aren't counted as the island's own gulls.
- It puts a minke whale carcass on a beach 40 to 150 m from the player, 1 to 7 m up from the sea's edge on dry land no more than 3 m above the sea, in land already made, lying along the shore, already going off a little (`spoil_start`), marked `stranded`.
- The F6 menu's Player page has "Wash a whale up on the nearest beach" (asked for by Kyle, 2026-12-24, for testing): `GameAuthority.debug_strand_whale` calls `Strandings.debug_strand`, which looks 8 to 40 m out first, then out to 90 and 150 m, and says so when no beach is that near; a co-op client's button is forwarded to the host (`ReplicaAuthority.FORWARDED`).
- Players within `news_m` hear "Gulls are crowding and crying over the shore to the ...: something big has washed up."
- The day last rolled isn't saved: a loaded game rolls again from the next day on, so a reload never brings a second whale the same day.

## Not built yet

- Seals, walrus and the otter; animals that hurt you; squid, octopus and the eels' runs; sea food that poisons you (pull requests 2 to 5).
- Open questions 4700 to 4708 in `docs/questions/q4700-sea-animals.md`.

Field guide entry "Porpoises, dolphins and whales"; tests in `tests/smoke_sea_animals.gd`; no save version change.
