# 2026-12-23: summer heat (question 3533)

Built Block's answer to question 3533 (b): summer only spoils food faster and dries wet things, using systems already built.
Design: `docs/design/summer-heat.md`. Plan: `docs/roadmap/seasons-and-weather.md`. Questions 3630 to 3632.

- New helper `SummerHeat` (`scripts/gameplay/summer_heat.gd`) and its numbers in `data/climate.json` "summer_heat" (checked by `GameData`).
- Food lying out in the open spoils at the air plus the sun's heat, which is highest at a clear midsummer noon (about 12 °C) and small in winter (about 3 °C), in place of the flat 1.5 times sun multiplier; a fixed climate (tests) keeps the old multiplier.
- Warm air above 15 °C (plus the sun out in it) speeds drying, up to twice as fast: `Weather.dry_share` (woodpiles, peat, cut grass, rack curing), drying rack food and garments, the clothes rack, greenware and mud bricks, a clay oven's cob walls, and a wet player out in the sun (drying only, not body warmth).
- Greenware's rain now comes from the new `Weather.wet_share`; before, a windy dry hour could count as negative rain through one minus `dry_share`.
- No save version change: nothing new is saved.
- Tests: `tests/smoke_summer_heat.gd` (step `smoke_summer_heat`, after `smoke_winter`).
- Question 3630 asks Block how this fits his question 2503 (a) answer, body heat running hot in the warm south biomes; nothing of body heat is built.
