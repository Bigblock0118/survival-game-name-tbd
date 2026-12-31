# Farming villages

Timber farming villages (Block, 2026-12-29 and 30): the first of the two kinds of village in `docs/roadmap/settlements-and-trade.md`, "Villages and cart traders".

## Where and when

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

## Not built yet

Villages don't grow or shrink, have no raids, guest beds, orders or crafts of their own, and the gate stands open.
