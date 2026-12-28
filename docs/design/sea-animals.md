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
- Models: small-voxel models in each animal's own shape and markings (`SeaModels`, Kyle, 2026-12-28; [textures-and-models.md](textures-and-models.md)); the tail and flukes beat up and down on the tail's pivot (the rig's `fluke` gait), and the basking shark swims with its mouth held open. The two items' icons and ground models are from `tools/items/sea_animal_art.py`.
  The stranded whale lies belly down (`LIE_FLAT`).
- Sounds: stand-in fish splashes in `data/sound.json` until the real animal sounds work replaces them.

### Whales seen far out

- `WhaleSightings` (`scripts/world/whale_sightings.gd`, added in `WorldStart.surroundings`) is a view only: no entity, nothing saved, nothing sent in co-op.
  The whale is the small-voxel minke, or a fin whale model of its own (`SeaModels.swimmer`; Kyle, 2026-12-28, of the plain grey cone before it: "the model is horrible"): the head breaks the surface first, then the back as far as the fin, and it sinks forward with its tail bent under.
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

## Seals, walrus and otters

- Grey seal, harbour seal, walrus and Eurasian otter (asked for by Kyle, 2026-12-24; the otter is the coordinator's pick, question 4705) live on the new habitat "coast": dry land 0.3 to `spawn.coast_m` (8 m) up from the sea's edge and no more than 2.5 m above the sea (`HaulOuts.coast_ok`).
- The walrus has `lat_min` 15, so it spawns only far north, where the sea ice is (`Climate.latitude_at`; never in the tests' fixed climate).
- `HaulOuts` (`scripts/gameplay/haul_outs.gd`, host only, from `Animals.step`) moves every species with `hauls_out` itself; its state is `haul` on the entity: "out" (hauled out, the default), "sea" or "in" (swimming back).
- Seals and walrus keep to some stretches of coast and leave the rest bare (`hauls_out.colonies`: the stretch size and the share used, by a hash of the stretch; `HaulOuts.colony_here`), so a haul-out is a find; one already at sea hauls out on the nearest beach, colony or not (Kyle, 2026-12-25, question 93736).
- Hauled out it lies still; a player within its flee distance (or a hit) scares it and its group, and it humps seaward (its `run`, a slow pace on land) to the nearest water at least 0.6 m deep, then swims (`hauls_out.swim`) `swim_m` out to sea, its head and back showing (`head_m`).
- With no such water within 40 m, or walled in by banks it can't climb (it tries half and quarter turns round a step first), it lies still and keeps watch for half a game hour (`HaulOuts.CORNERED_H`) before it looks again, and rests once its fright wears off (Kyle saw seals freeze in his test copy, 2026-12-25: scared seals with no water in reach searched again every frame, about 34 ms each, and lay stuck).
- Coming in to haul out, a bank too high to climb sends it back out to try another beach later.
- It stays out `back_h` game hours, then, once no player is within one and a half times its flee distance, swims back to a coast spot near it and hauls out again; a player on the beach as it comes in sends it out again.
- A species with `defends` stands its ground within `defends.m` instead: it faces the player, says so once, and bites every `bite_s` within `bite_m` (`Animals.bite`), until it is below 45% of its health, when it flees like the rest.
  Grey seal bulls defend only in the autumn pupping season (`defends.months` 6 to 8) and only the `share` of the herd that are bulls (by id); walrus defend all year.
- Carcasses: grey seal seal skin, 6 blubber, 10 meat; harbour seal seal skin, 4 blubber, 6 meat; walrus walrus hide, 10 blubber, 20 meat and 2 walrus tusks; grey seals, harbour seals and walrus also give 3, 2 and 4 portions of liver; otter otter pelt and a little meat.
- Seal liver poisons (part 5 of Kyle's sea animals, sea food that poisons you, asked for by Kyle, 2026-12-24): `seal_liver` and `seal_liver_cooked` carry a `poison` of kind `vitamin_a` (data/survival.json `poisoning`), too much vitamin A as in real seal and polar bear liver.
  Six hours after a portion come a splitting headache, drowsiness and sickness for twelve hours, then a day of peeling skin; one portion costs about a sixth of your health, and cooking doesn't help.
  `WildFoods.after_eating` starts the course of any item's `poison` that isn't a mushroom's (the same lines as in pull request 813, so the two merge cleanly).
- Seal skin and otter pelt go the beaver pelt's way (scrape, then dry into rawhide or brain-tan and smoke into tanned sealskin or otter fur); walrus hide is scraped and dried into rawhide that cuts into 36 cordage; sealskin and otter fur make foot wraps, mitts, a hat or a cloak, and a walrus tusk makes a tusk scraper.
- Seals and walrus count in the "seals" game stock (`WildStocks`); seal and walrus tracks use the webbed-foot print, made bigger, and the otter the beaver's (question 93733).
- Models (`SeaModels`, as above): the seals and walrus lie on their bellies and sway their hind flippers as they go (the "fluke" gait); the otter walks on four legs.
  Item art from `tools/items/seal_art.py` (`assets/models/voxel_items_seals.json`).
- Field guide entry "Seals, walrus and otters"; stand-in sounds (`data/sound.json`) until the sound clips thread wires seal calls; tests in `tests/smoke_seals.gd`; no save version change (the new keys are on animal entities, saved like the rest).

## First draft on main (pull request 937)

- Seals, walrus and the otter (above); squid, octopus and the eels' runs (`docs/design/squid-octopus-eels.md`); sea food that poisons you (`docs/design/sea-poisons.md`); animals that hurt you, the orca included (`docs/design/sea-dangers.md`).
- Open questions 4700 to 4708 in `docs/questions/q4700-sea-animals.md` and 93731 to 93735 (93736 answered) in `docs/questions/q93730-seals.md`.

Field guide entry "Porpoises, dolphins and whales"; tests in `tests/smoke_sea_animals.gd`; no save version change.
