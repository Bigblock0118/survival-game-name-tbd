# Cold water and cold shock (current design)

Asked for by Kyle (2026-12-24): "cold water shock: the sea chills you fast, so swimming far in spring is deadly".
First draft on branch `claude/project-thread-qxg6qq` (pull request 784), built to the recommended answers of questions 93721 to 93724 (`docs/questions/q93720-cold-water.md`), which stay open until Kyle answers them.
When a branch changes this system, it updates this file in the same pull request.

- **The water's temperature** (`ColdWater.water_c`, `season_c`; `data/survival.json` water "cold").
  It follows the seasonal mean air temperature (no day-to-day weather) by latitude, some time behind it, with a smaller swing about the year's mean.
  The sea lags about two months and swings half as far: at the start latitude about 2.5 degrees in early spring and 15 in late summer, colder north (`sea`).
  The low was about 5 before the start's midwinter went to -5 °C (Block, question 91007, pull request 910): the water follows the air's seasonal mean.
  Rivers, streams and ponds lag less and swing more, down near freezing in winter (`fresh`).
  Which one is from the seed: `Sea.at` for the column.
  A fixed climate (tests) keeps the old single `water.water_c` (8 degrees).
- **The chill** is as before (`Survival.water_chill_per_hour`: a share of every degree the skin is above the water, scaled by depth), now with the water's own temperature from the step's `water_c` (`PlayerSurvival` reads it where the player stands).
- **Cold shock** (`ColdWater.breath_mult`): for the first `shock.minutes` game minutes after you go in deeper than `in_m`, your breath under water lasts up to three quarters less (all of it at `shock.full_c` and colder, none from `shock.below_c`), and going in says "The cold water takes your breath away!".
  So a wave over the head early in a cold swim can drown you.
  The time in the water is the vitals' `cold_in_h`, cleared when you come out.
- **Numb arms, swim failure** (`ColdWater.step`, `swim_mult`, `can_climb`): swimming (chest under) in water under `tire.below_c` numbs the arms, the vitals' `cold_arms` from 0 to 100, over `tire.minutes_cold` game minutes (90, about 3 real minutes) at 5 degrees and colder, slower in milder water.
  From `slow_from` swimming slows (to `slow_mult` at 100), and at 100 you can't pull yourself out up a bank (`Swimming.climb_velocity`'s `can_climb`), so you must find a shallow shore to walk out.
  Standing shallower than `in_m` they come back over `recover_minutes`.
  Two messages warn: going numb, then too numb to climb.
- **Clothes in the water** (`ColdWater.clothes_keep`, `clothes_drag`): worn clothes, counted wet, keep `keep_per_c` of the chill off for each degree of warmth they still give, at most `keep_max` (fur and wool keep the most); their weight over `free_kg` slows swimming.
- Timing: a game minute is two real seconds, so the real "1-10-1" (a minute of shock, ten of useful swimming, an hour to black out) is shortened like everything else: half a minute of shock, a few minutes of swimming, hypothermia within the game hour as before.
- Swimming reads the vitals the host sends (`authority.vitals`), so co-op needs no new request.
- No save change: the new vitals keys are read with defaults.
- Tests: `tests/smoke_cold_water.gd`. Field guide: "Water, swimming and drowning".
