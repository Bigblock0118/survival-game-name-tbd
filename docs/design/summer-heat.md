# Summer heat (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- Summer heat (decided by Block, 2026-12-23, question 3533 (b): "summer only spoils food faster and dries wet things, using systems already built"; `SummerHeat`, `scripts/gameplay/summer_heat.gd`; numbers in `data/climate.json` "summer_heat"; questions 3630 to 3639).
- **No heat meter.** The body is untouched: body warmth, thirst and exhaustion don't change with the heat.
  How this fits the warm south biomes' body heat (Block, question 2503 (a)) is question 3630.
- **The sun's heat (`SummerHeat.sun_c`):** degrees the sun adds to a thing lying out in it.
  At solar noon under a clear sky it is `sun_winter_c` (3 °C) at midwinter, rising to `sun_summer_c` (12 °C) at midsummer (by `Calendar.light_phase`), scaled by the height of the day's sun (`Calendar.daylight`, 0 at night) and cut by cloud (times 1 - cloud, from `Weather.at`).
- **Food lying out in the open** (`Spoilage.step_item`, open sky above it) spoils at the air plus nearby fires plus the sun's heat (`Spoilage.temp_mult`, doubling every 10 °C), in place of the old flat `sun_mult` (1.5 times in daylight under a sky that wasn't overcast).
  At midsummer noon under a clear sky that is about 2.3 times the air's rate, at an equinox noon about 1.7 times, at midwinter noon about 1.2 times; summer's warmer air already spoils food faster everywhere (carried, stored, on a fire) as before.
  Food on a drying rack still dries in the sun rather than spoiling more (`DryingRacks`).
- **Drying (`SummerHeat.dry_mult`):** things dry `1 + dry_per_c` (6%) faster for each degree the heat they feel is above `dry_from_c` (15 °C), at most `1 + dry_max_add` (twice as fast).
  The heat is the air (`Climate.air_c`), plus the sun's heat when nothing roofs the thing over (`Weather.exposed`).
  Air cooler than 15 °C changes nothing, so cool days and winter dry things as before; a summer day's average is about 1.5 times out in the sun and 1.3 times under a roof.
  `SummerHeat.dry_over` averages it over the hours being stepped (one sample a game hour, up to 96), so a catch-up after time away comes out the same.
- **What it dries:**
  - Everything that already used `Weather.dry_share` (woodpiles seasoning wood and brush, peat stacks, cut grass drying on the ground, birch bark on a drying rack): out in the open the heat joins the wind in dry weather, and under a roof the warm air alone speeds it.
  - Food drying on a drying rack (`DryingRacks.dry_food`, beside the sun and fire speed-ups), and wet fur and leather hung on a drying rack or a clothes rack (`Clothing.rack_dry`, `Clothing.dry_hung` with the hours scaled).
  - Greenware and wet mud bricks lying out (`Pottery.dry_item`, `dry_stack`'s `heat`), whose rain now comes from `Weather.wet_share` (the share of the hours rain falls on them) instead of one minus `dry_share`.
  - A finished clay oven's damp cob walls (`Oven.dry_heat`, passed to `Oven.step` by `Fires.step_all`).
  - A wet player out in the open (not roofed over): the sun's heat counts as felt warmth for drying only (`Survival.step` ctx `sun_c`), and for the worn fur and leather that dry with them (`Clothing.step_wet`); body warmth ignores it.
- **Not touched:** greenware carried in the hands, retting fibre (rotting, not drying), salt boiling, ponds and troughs (water doesn't evaporate), crops.
- **A fixed climate (tests)** keeps everything as before: `sun_c` is 0, `dry_mult` is 1 and food in the sun keeps the flat `sun_mult`.
- **Nothing is saved:** it is all worked out from the game clock and the weather, so there is no save version change and co-op clients agree; the host steps every one of these.
- **Field guide:** the "Seasons, weather and air temperature" page has a "Summer heat" paragraph, and the drying rack page says it dries faster in warm summer weather.
