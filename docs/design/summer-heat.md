# Summer heat (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

- Summer heat (decided by Block, 2026-12-23, question 3533 (b): "summer only spoils food faster and dries wet things, using systems already built", then question 3630 (c): body heat runs hot in any hot summer too; `SummerHeat`, `scripts/gameplay/summer_heat.gd`; numbers in `data/climate.json` "summer_heat"; questions 3630 to 3639).
- **Body heat runs hot (Block, 2026-12-23: question 2503 (a), and question 3630 (c), "body heat in any hot summer").** No new meter: the Body meter goes above normal (37 °C), in any hot weather, not only in the warm south biomes (`SummerHeat.heat_load_c`, `step_body`, `hot_stage`; numbers in `data/survival.json` body "hot").
  - **The heat load:** the air, plus whatever cools the air you feel (wind, a shelter keeping a hot day out), plus the sun's heat out in the open (`sun_c`, passed in the survival step's ctx), plus `clothes_share` (half) of the worn clothes' warmth, plus `work_c` (6 °C) at full work, less `wet_cool_c` (10 °C) when soaked, by wetness.
    A fire's warmth doesn't count (standing by a fire doesn't overheat you).
  - **Heating and cooling:** above `from_c` (30 °C) the core warms `heat_per_c_hour` (0.08 °C) an hour for each degree over, up to `max_c` (42 °C); at or below it a core above normal cools back `cool_per_hour` (0.6 °C) plus `cool_per_c_hour` (0.05 °C) for each degree under, and faster in water (the same chill as in the cold).
    So shade, fewer clothes, rest, rain, wet clothes and a swim cool you; resting at a clear midsummer noon (about 27 °C air and 11 °C of sun) heats you to Hot in about an hour, and hard work about twice as fast.
  - **Stages:** Hot above 37.5 °C (thirst 1.5 times), Overheating above 38.5 °C (thirst 2 times, slower, clumsier, tiring faster, no healing), Heatstroke above 40 °C (thirst 2.5 times, much slower, no sprinting, 6 health an hour); dying while in the Heatstroke stage (its harm took the last health) is "heatstroke", with its own line on the death screen.
    They take the cold stages' place in the Body meter, the stage messages ("Cool down": get into shade, take off heavy clothes, rest, drink, get wet) and the effects on speed, crafting, sprinting and exhaustion.
  - **HUD:** a "Heating up" badge while the load is over `from_c` (the load is kept on the vitals as `heat_c`), and "Cooling down" while a hot body cools back.
  - A fixed climate (tests) is never hot enough to heat anyone.
- **The sun's heat (`SummerHeat.sun_c`):** degrees the sun adds to a thing lying out in it.
  At solar noon under a clear sky it is `sun_winter_c` (3 °C) at midwinter, rising to `sun_summer_c` (12 °C) at midsummer (by `Calendar.light_phase`), scaled by the height of the day's sun (`Calendar.daylight`, 0 at night) and cut by cloud (times 1 - cloud, from `Weather.at`).
- **Food lying out in the open** (`Spoilage.step_item`, open sky above it) spoils at the air plus nearby fires plus the sun's heat (`Spoilage.temp_mult`, doubling every 10 °C), in place of the old flat `sun_mult` (1.5 times in daylight under a sky that wasn't overcast).
  At midsummer noon under a clear sky that is about 2.3 times the air's rate, at an equinox noon about 1.7 times, at midwinter noon about 1.2 times; summer's warmer air already spoils food faster everywhere (carried, stored, on a fire) as before.
  Food on a drying rack still dries in the sun rather than spoiling more (`DryingRacks`).
- **Drying (`SummerHeat.dry_mult`):** things dry `1 + dry_per_c` (6%) faster for each degree the heat they feel is above `dry_from_c` (15 °C), at most `1 + dry_max_add` (twice as fast).
  The heat is the air (`Climate.air_c`), plus the sun's heat when nothing roofs the thing over (`Weather.exposed`).
  Air cooler than 15 °C changes nothing, so cool days and winter dry things as before; a summer day's average is about 1.5 times out in the sun and 1.3 times under a roof.
  `SummerHeat.dry_over` averages it over the hours being stepped (one sample a game hour, up to 96), so a catch-up after time away comes out the same.
  Each average is kept (Engine metadata, up to 512) for the same span at nearly the same place (64 m, a hundredth of a degree of latitude, half a degree of height cooling, the world's weather seed and the F6 weather preset), so every woodpile, rack and pot in an active-area cell catching up together pays for one: 96 samples cost about 2 to 4.5 ms here, a kept one a few microseconds.
  `Weather.dry_share` takes the sun's cloud from the same weather sample as its rain.
- **What it dries:**
  - Everything that already used `Weather.dry_share` (woodpiles seasoning wood and brush, peat stacks, cut grass drying on the ground, birch bark on a drying rack): out in the open the heat speeds whatever drying the rain leaves (the wind only in dry weather), and under a roof the warm air alone speeds it.
  - Food drying on a drying rack (`DryingRacks.dry_food`, beside the sun and fire speed-ups), and wet fur and leather hung on a drying rack or a clothes rack (`Clothing.rack_dry`, `Clothing.dry_hung` with the hours scaled).
  - Greenware and wet mud bricks lying out (`Pottery.dry_item`, `dry_stack`'s `heat`), whose rain now comes from `Weather.wet_share` (the share of the hours rain falls on them) instead of one minus `dry_share`.
  - A finished clay oven's damp cob walls (`Oven.dry_heat`, passed to `Oven.step` by `Fires.step_all`).
  - A wet player out in the open (not roofed over): the sun's heat counts as felt warmth for drying (`Survival.step` ctx `sun_c`), and for the worn fur and leather that dry with them (`Clothing.step_wet`); body warmth below normal ignores it, and the heat load above uses it.
    Block decided that the sun should warm a cold body too (2026-12-29, question 3633); not built yet.
- **Not touched:** greenware carried in the hands, retting fibre (rotting, not drying), salt boiling, ponds and troughs (water doesn't evaporate), crops.
- **A fixed climate (tests)** keeps everything as before: `sun_c` is 0, `dry_mult` is 1 and food in the sun keeps the flat `sun_mult`.
- **Nothing is saved:** it is all worked out from the game clock and the weather, so there is no save version change and co-op clients agree; the host steps every one of these.
- **Field guide:** the "Seasons, weather and air temperature" page has a "Summer heat" paragraph (body heat, food in the sun, drying), and the drying rack page says it dries faster in warm summer weather.
