# Oil seeds in the juice press (2026-12-21)

Asked for by Block (question 1501 (c), answered on a card 2026-12-21: the press also squeezes apples and other fruit when they come, and oil seeds, flax into linseed oil and beech nuts).
Branch `claude/linseed-press`, stacked on `claude/project-thread-he3ce4` (the flax PR), because the oil seed is the flax seed it adds.
Design: `docs/design/juicing.md`.

## What the player sees

- The juice press takes flax seed: right-click seed onto it (three at a time make a pressing), hold the left mouse button to turn the crank, and draw the linseed oil off with a container.
  A seed cake is left to take out (E) and put on the compost.
- Linseed oil can't be drunk, but poured into a lamp set down it burns like rendered fat.
- Seeds are never strained through a cloth (`press_only`), and mash still is.
- Icons and ground models for the seed cake (preview posted in the thread); the field guide's press page has an "Oil seeds" paragraph.

## How it works

- An item's `strains_into` may carry `takes` and `press_only`; `Juicing.pressable`, `takes` and `is_mash` read them; `JuicePress` loads a pressing's worth at a time, only turns with a full pressing and uses up `takes`.
- `FoodLiquids.wants_lamp` and `fill_lamp` take any liquid with `fuel_l`.
- No new `request_*`, no save version change.

## Tested

- New step `smoke_press_seeds`; `smoke_juicing`, `smoke_guide`, `smoke_flax_crop` and `smoke_lights` pass alongside it.

## Left

- Apples and cider (no fruit trees yet: the press takes any item with `strains_into`), beech nuts (no beech trees yet).
- Questions 1756 to 1759: more oil seeds, other uses of the oil, the numbers, seed cake.
