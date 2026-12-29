# The run up to the first winter

The plan is in [the first winter roadmap](../roadmap/first-winter.md) (Block, 2026-12-28).
It builds no quests: the autumn itself shows what to gather before the cold.

## The autumn nut harvest

- Acorns (`oak_acorns`) and beech nuts (`beech_mast`) lie under their trees in autumn only (`data/plants.json`: the month-gated `mature` stage and the `hidden` stage, as the fallen fruit of the wildwood uses).
- In spring, summer and winter nothing shows there and nothing can be aimed at or gathered, so a new world, which starts in spring, has none until autumn.
- E gathers 12 from a patch.
- A picked patch fills again about 10 autumn days later (`regrow_days` 5, counted at autumn's half growing speed), so there are two or three falls in a 28-day autumn.
- A patch picked too late for another fall has its next one the following autumn.
- Squirrels still leave buried acorns in late autumn and winter.
- The check is `tests/smoke_first_winter.gd`.

## Signs of winter

All of them are things to see or hear; none counts days (Block, 2026-12-29, question 116503) and none changes what the cold does.
The numbers and lines are `data/climate.json` `winter_signs`, and the rules are `scripts/gameplay/winter_signs.gd`.

- **Hoarfrost:** when the air is near freezing and it isn't raining, the ground and tops open to the sky and the grass turn pale.
  It is drawn only (the `frost_look` shader global, set by `season_look.gd`), and fades as the day warms.
- **Geese flying south:** for the first days of late autumn a V of 9 to 15 geese passes high overhead twice a day, calling (`scripts/world/geese_view.gd`).
  It is a sign only: the grey geese on the shores stay all winter and can still be hunted (Block, 2026-12-29).
- **The sky:** looking at open sky in autumn (I) adds a thought about the lower sun, a different one in each autumn month.
- **Camp talk:** trading with a camp in autumn, its people say a line about the season.
- The first frost brings a first-time tip, and the field guide has a page, "Signs of winter".
- The checks are `tests/smoke_winter_signs.gd`.

## Judging the stores

`scripts/gameplay/store_check.gd` reads how long food has left where it is, without changing anything.

- **I on a set-down store** says, as a thought, what goes first and roughly when, and what lasts longest if that is another food. The crosshair box shows the key when the store holds food.
- **Food in an open store**, pointed at, gets a line: "Here: starts to spoil in about 40 days."
- The estimate goes by that store's warmth, damp and snow as they are now, averaged over a day; a passing shower is left out, and it doesn't forecast the seasons turning.
- Pickled and salted food is judged as such.
- **The journal** notes "I lived through my first winter" in the first spring, for a player who was there before that winter began and didn't die during it.
- The checks are `tests/smoke_store_check.gd`.
