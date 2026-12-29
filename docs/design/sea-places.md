# Fishing banks, boulder reefs and lagoons (current design)

Asked for by Kyle (2026-12-28), who said the sea "feels empty" and picked three places from a list: fishing banks, boulder reefs and lagoons.
The aim is that life is noticed there: most of the sea stays bare, and these three stand out.
This is a first draft; the numbers are question 108311.
When a branch changes this system, it updates this file in the same pull request.

## Where they lie

- `SeaPlaces.places_of(basin, seed)` works out the banks and lagoons of a sea basin from the seed alone, and `Basins.seas_for` hands them to every column with the shoals and skerries.
- **A fishing bank** is at least 235 m from any shore, an island's too; of 40 spots tried in a basin the one furthest from land wins, and a basin with no such spot has none, so about half the seas have one.
  It is 75 to 115 m in radius: a broad shoulder 23 m deep, where adult cod keep, and a rocky knoll in its middle that comes up to 8 m and grows kelp.
  A trough of deeper water lies round it, so that it stands out where the sea is only a shelf.
- **A boulder reef** is a patch of the sea bed some 50 m across, 130 to 350 m out (`SeaBiomes.in_boulders`): bare rock with boulders 2 to 6 m high, their tops at least 3.5 m under high water, so that at the lowest tide what grows on them is still covered.
  Kelp keeps to the other rocky reefs.
- **A lagoon** lies just in from the mainland's shore, one or two to a sea, on a stretch toward the land beside that sea basin with no rock shelf, stream, shoal or river delta: a bar of pebbles 13 m wide, then salt water up to 2.5 m deep.

## A lagoon's water

- It stands at the sea's level but isn't the sea (`Sea.at` is false there): no tide, no waves, no currents.
- It is brine, as salt as the sea (`Salt`), so it can be boiled for salt and not drunk.
- `ColdWater.season_in("lagoon", ...)` gives its warmth (`data/survival.json`): warmer than the sea in summer, colder in winter, since it is shallow and still.
- A species lives there with `waters: "lagoon"` (only there) or `lagoon: true` (there as well): mute swans, young mullet, eels and flounder.
  Plants with a `"lagoon"` density grow on its bed: eelgrass, cockles and a few shore crabs.

## What lives there

- `data/animals.json` `sea_places` says what crowds each place: at a bank three times the cod and twice the herring, porpoises, dolphins and squid, on a boulder reef three times the lobsters and congers and twice the octopus.
  `SeaPlaceLife.crowd` multiplies the most that gather, the chance they come and how often they take a hand line; stocks still thin where too many are taken.
- Up to three grey seals swim over a bank and never make for land (`SeaPlaceLife.step_seal`); every other seal still hauls out as before.
- Anemones, sponges and sea fans grow only on boulder reefs (`where: "sea_boulders"`), on the boulders' tops and, with `wall` set, straight out from their sides (`GenPlacement._place_boulder_growth`, `PlantPlacement.wall_basis`).
  Each stand is a crowd about a metre across on a coloured crust, so a rock looks covered with few of them, and its model is kept coarse because hundreds are drawn at once.
  Past 14 m a lighter copy of it is drawn (`_lod1`, cells twice as large, about a quarter of the triangles, no shadow), and how each stand is drawn is kept between camera moves (`PlantLooks`, `docs/design/textures-and-models.md`).
  Anemones are food once roasted and sting raw; a sponge feeds a plot or the compost; a sea fan gives nothing.
- A lagoon has a pair of swans, slow to move off, and schools of 10 to 14 young mullet.

## The birds and the shoal at a bank

- `BankLife` is a view only, made on each screen: eleven gannets that circle by day and dive one after another, seen from 420 m off, and a shoal of 260 small fish turning under them, drawn from 70 m.
- They can't be hunted or netted; the cod, herring, seals and porpoises there are real animals.
- The birds are two MultiMeshes and the shoal four, with shared meshes and materials, so a bank costs a handful of draw calls and nothing at all elsewhere.

## Trying it

The F6 panel's "Sea" row jumps to the nearest fishing bank, boulder reef and lagoon.
Checks: `tests/smoke_sea_places.gd`.
