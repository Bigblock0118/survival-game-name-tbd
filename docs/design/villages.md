# Villages

Timber farming villages and iron age stone villages (Block, 2026-12-29 and 30): the two kinds of village in `docs/roadmap/settlements-and-trade.md`, "Villages and cart traders".

## Farming villages: where and when

World generation finds at most one place a village could stand in each 512 m region (`VillageSites.place_region`, after every other camp), from the seed and the terrain alone, so every save agrees.
The start region's is 250 to 500 m from where a new game starts.
Nothing is built by the world.
Once a player has sown a field (`Farming.sow`, or a save that already has crops), a village is put up the first time a player comes within `build_m` of its place, unless a player has built there or camps within `clear_m`.
It is built a little each frame (`Villages.build_some`), and from then on it is part of the save like anything a player builds.
Its buildings are worked out in small groups as the work reaches them, and the fire, beds, fields and animals go in over separate frames, so no one frame stalls.

## What is in it

`VillageLayout` works out every piece from the site: ground levelled flat, a log wall with a gate, five timber-framed thatch houses with a bed each round a green, a fire, a well with a paved rim, a field of crops and a hurdle pen with goats and sheep.
The villagers feed, water and weed for themselves.

## People and trade

The village keeps a record like a band's (`authority.settlements["villages"]`), so the trade window, prices and standing are Settlements'.
Its people are `person` entities with `village` set, drawn near players and walking between spots on the green, so no walk crosses a wall.
Their goods come by season (`data/villages.json`).
Band camps' people say which way the nearest village lies, and its fire sends up smoke seen from far off (`BandSmoke`).

## Theft

Taking a building piece, reaping a field or striking an animal lowers your standing with the village.
Missing pieces are put back when its people come out, at most once a season.
Their animals can't be handled.

## Stone villages

`Villages` runs both kinds and asks `VillageSites.layout` and `Villages.cfg_of` which plan and numbers a village has; its id starts `v:` or `sv:`.
What only a stone village does is in `StoneVillages`.

**Where:** at most one in each 512 m region, never within `min_m` of where a new game starts.
Level ground 48 m across is slow to find, so a region made in the background looks over several frames (`VillageSites.stone_begin` and `stone_some`); the place is the same either way.

**When:** once someone has pulled an iron bloom and a machine has run on power.
A message says so, bands tell the way, and a tall dark column of smoke shows from `smoke_m`.

**What is in it** (`StoneVillageLayout`): a dark stone wall with battlements, four corner towers and a gatehouse; a great hall, three houses and an open grain barn under slate, with barred windows; a cobbled square and streets, a fire, a well, a field and a pen of iron bars.
Two plots are left green for the mill and the smithy.

**The gate:** one grille of nine iron bars that slides down in `slide_s` seconds, and up again (Block, 2026-12-31: "the gate need to close smoothley").
`StoneVillages.work_gate` decides, `VillageGateViews` draws it sliding, and the bars are blocks only once it is down.
It is down at night unless someone they don't mind is within `open_m`, and down by day while someone they are angry with is within `shut_out_m`.
It never comes down on anyone: with someone in the gateway it goes back up until they are through.
A bar someone takes is not put back until the village mends itself, so the gate gives no free iron.

**Trade:** as the farming villages, with flour, salt, leather, charcoal, wrought iron bars and the village's own stone, cobbles and iron bars.

## Not built yet

Stone villages have no mill or smithy yet.
Villages don't grow or shrink, have no raids, guest beds, orders or crafts of their own, and a farming village's gate stands open.
