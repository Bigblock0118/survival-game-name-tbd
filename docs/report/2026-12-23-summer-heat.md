# 2026-12-23: summer heat (question 3533)

Built Block's answer to question 3533 (b): summer only spoils food faster and dries wet things, using systems already built.
Design: `docs/design/summer-heat.md`. Plan: `docs/roadmap/seasons-and-weather.md`. Questions 3630 to 3633.

- New helper `SummerHeat` (`scripts/gameplay/summer_heat.gd`) and its numbers in `data/climate.json` "summer_heat" (checked by `GameData`).
- Food lying out in the open spoils at the air plus the sun's heat, which is highest at a clear midsummer noon (about 12 °C) and small in winter (about 3 °C), in place of the flat 1.5 times sun multiplier; a fixed climate (tests) keeps the old multiplier.
- Warm air above 15 °C (plus the sun out in it) speeds drying, up to twice as fast: `Weather.dry_share` (woodpiles, peat, cut grass, rack curing), drying rack food and garments, the clothes rack, greenware and mud bricks, a clay oven's cob walls, and a wet player out in the sun (drying only, not body warmth).
- Greenware's rain now comes from the new `Weather.wet_share`; before, a windy dry hour could count as negative rain through one minus `dry_share`.
- No save version change: nothing new is saved.
- Tests: `tests/smoke_summer_heat.gd` (step `smoke_summer_heat`, after `smoke_winter`).
- Body heat runs hot (Block, question 2503 (a), widened to any hot summer by question 3630 (c) on a card): a heat load (air, sun out in it, half the clothes' warmth, work, less wet skin; a fire doesn't count) over 30 °C heats the core above 37 °C; Hot, Overheating and Heatstroke stages make you thirstier and slower, and heatstroke costs health and can kill ("heatstroke" death with its own tip); shade, fewer clothes, rest and water cool you; HUD badges "Heating up" and "Cooling down".
- After Grok's review: a death is labelled "heatstroke" when the Heatstroke stage's harm took the last health, so the label and the stage agree at exactly 40 °C (the separate `heatstroke_c` number is gone); the drying averages are kept per place and span, so a cell catching up after days away pays for one 96-hour average instead of one per woodpile, rack and pot; whether the sun should warm a cold body is question 3633.
