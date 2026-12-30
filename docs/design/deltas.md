# River mouths as deltas (current design)

Picked by Kyle (2026-12-28): "River mouths: wide, muddy deltas with reeds, birds and lots of fish".
First draft on main (pull request 1083).
When a branch changes this system, it updates this file in the same pull request.

## Where and how (`Deltas`, `scripts/world/deltas.gd`)

- A basin's big river (its outflow) that runs into the sea ends in a delta, from the seed alone: a Vector4 (x, z, radius, 0) on its channel (`"delta"`), set by `Basins._add_outflow`.
  Its radius is 90 m and 6 m more for every metre of the river's half width, its edge wandering by `WOBBLE`.
- Up to two side channels fork off where the river comes down to the sea's level and run out across the flats (channels flagged `"branch"`: no spring, no ford, at the sea's level throughout).
- `Deltas.share` is how much a spot lies in one, 1 round the mouth to 0 at its edge.
  The column generator raises the sea's bed there to flats 0.5 to 1.5 m deep at high water, so the tide bares much of them, lays them with mud (`estuary`, question 98803), and lowers the land beside the mouth.
  Rock shelves, cliffs, reefs, boulder reefs, lagoons, tide pools and sea caves keep off it (`MUDDY`).
  A river's current carries on over the flats.
- `GenPlacement._place_delta` grows reeds, cattails and rushes on the mud and in water up to about half a metre deep (`"delta"` in `data/plants.json`, how thick at the mouth).

## Birds and fish (`data/animals.json` "deltas")

- Ducks, geese and otters gather `bird_mult` (2) times as many near a player there (`Deltas.gather_mult`, in `Animals._spawn_species`), and fish `fish_mult` (2) times as many.
- Fish are `fish_mult` times as quick to a trap, a net or a line fished by hand (`Deltas.odds`, in `WildStocks.scaled_odds`); a delta is fished out like any water.

Tests: `tests/smoke_deltas.gd`.
