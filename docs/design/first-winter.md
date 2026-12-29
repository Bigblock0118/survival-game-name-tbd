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
