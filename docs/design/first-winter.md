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

## The autumn gathering

Once a year, in the middle of autumn, people from several camps meet at one place (Block, 2026-12-29).
The rules are `scripts/gameplay/autumn_gathering.gd`, the place is `scripts/world/gathering_site.gd`, and the numbers are `data/trade.json` `autumn_gathering` (questions 133201 to 133204).

- **The place:** one flat, dry spot in each world, 800 to 1500 m from where a new game starts.
  It is worked out from the seed and changes nothing the generator makes, so saves made before it keep working.
  The first time a player comes near, the ground is levelled and cleared and a standing stone, four lean-tos and a fire pit are put up (what a player has built there stays).
- **When:** days 12 to 14 of a 28-day autumn, every year; from day 10 the fire is lit, the elder is there and the smoke is up.
  Nothing announces a date, and missing it costs nothing.
- **The smoke:** a dark column about 90 m tall, seen from 2 km and drawn through the haze (`BandSmoke`).
  Band camps say the gathering fire is lit, and which way.
- **The people:** seven, from different camps, and the copper trader once copper is known.
  They share one record, so the trade window and goodwill work as at a camp, and goodwill is kept from year to year.
- **Trade:** winter goods in far larger amounts than a camp holds, asked at their worth.
  Taking their shelters or stone apart while they are there is held against you.
- **News:** the elder marks the gathering and the camps within 1.5 km on a carried bark map.
- **I** on the standing stone, at any time of year, says people meet there in autumn.
- A first-time tip and the field guide page "The autumn gathering".
- The checks are `tests/smoke_autumn_gathering.gd`.

## The great cavern

One huge cave in each world with far more copper than a hill near home (Block, 2026-12-30).
The rules are `scripts/world/great_cavern.gd` and the numbers `data/caves.json` `great_cavern` (questions 133801 to 133804).

- **The place:** 1600 to 2000 m from where a new game starts, under ground that rises from a level, dry approach.
  It is worked out from the seed (behind the loading screen) and lies wholly inside one region, which makes it as it is built, so it needs a new world.
- **The way in:** 7 m across and 4 high, dropping one block at a time, so the ox cart climbs it.
- **The hall:** about 40 by 26 m and up to 11 high, with a still pool, stalactites, and stalagmites off the cart's road.
  It is as dark as any cave, and air, sound and food keeping there follow the cave rules.
- **The vein:** a band two blocks tall round the walls, about 300 blocks of copper ore, about a third of it grey ore.
  Mining it follows the usual cave-in rule, so a long opening needs timber frames.
- **Finding it:** a pale limestone crag about 15 m tall stands over the mouth, and low white mist rises there on cold mornings (`BandSmoke`).
  The gathering's elder draws it on a carried bark map, on a new page if none reaches it, and coming within 30 m notes it in the journal and marks carried maps.
- The field guide page "The great cavern"; it has no first-time tip, since there is nothing new to carry or press there.
- The checks are `tests/smoke_great_cavern.gd`.

## The season length choice

A new world can be made with 14-day seasons instead of 28 (Block, 2026-12-28, question 116501); `scripts/gameplay/season_length.gd`.

- **Picked** on the New game page, with a line saying which day the first winter starts and about how many hours of play that is. It is fixed for the world.
- **Kept** in `world.cfg` and in the save. A joined player gets it with the host's world. A save from before the choice opens with 28.
- **On the calendar** before the world's land is made: `Calendar.cfg()` is then a copy of `data/climate.json` `calendar` with the season's length, the start day and the longest day scaled.
- **Dates in the year** that data writes for 28-day seasons go through `Calendar.year_day`: the warmest day and the ground's lag, the autumn colour's shift by latitude, birch sap, the bee swarm, forecast and sealing days, winter grain's spring growth, and camp visits. A new one does too.
- **Things counted in days** don't change (Block, 2026-12-30): growing and regrowth, spoiling, breeding, fires, traps, map wear and the moon.
- The checks are `tests/smoke_season_length.gd`.
