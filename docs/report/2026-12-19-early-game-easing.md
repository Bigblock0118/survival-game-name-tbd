# Build report: easing the early game (2026-12-19)

Branch `claude/project-thread-sm577a`, from Block's 2026-12-19 playtest notes; the plan is in `docs/roadmap/m6-early-game-easing.md`, open questions 760 to 762.

- Hunger: stomach empties twice as fast, full start, Hungry below 1,200 kcal, healing while just Hungry, nutrients fade half as fast, cattail roots 100 kcal, burn 35 resting and 30 more working (`data/survival.json`, `data/items.json`, `Survival.step`).
- First fire: fire drill from two dry sticks (`fire_drill_sticks`), drills last four times as long, damp wood catches on burning kindling after twice the kindling time (`Fires`, `data/fire.json` `damp_catch_mult`), mullein tinder.
- Weather: no rain or snow before 06:00 on day 2 (`Weather.dry_start_share`, `climate.json` `weather.dry_start`).
- Hints: direct lines with keys, "Before dark:", first-night lines (`ProgressHints.night_hint`, `Fires.hours_left`), start tip.
- Field guide: first day, fire, health and weather pages updated.
- Tests: `tests/smoke_first_day.gd` (new step `smoke_first_day`), `tests/smoke_hints.gd` updated for the new ladder and lines, survival checks updated for the new numbers.
