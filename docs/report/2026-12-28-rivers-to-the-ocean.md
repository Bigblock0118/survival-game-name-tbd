# Rivers to the ocean (2026-12-28)

Asked for by Kyle, with Block's agreement passed on by Kyle; pull request 1083.

## What changed

- About 92% of lakes drain to the sea (428 of 465 over 8 seeds; 22% before), and the start lake does in 7 of 8.
- The sea covers about 35% of the map (26 to 42% by seed), as joined-up seas with bays; the nearest coast is 2.7 to 3.9 km from the start.
- Rivers are long: they run on through pools instead of ending in a lake each valley, take in side rivers, bend on low ground and widen toward the sea.
- The current runs toward the sea everywhere, through lakes and pools too.
- Big rivers end in muddy deltas with side channels, reeds, cattails and rushes, twice the ducks, geese and fish (`docs/design/deltas.md`).
- Hot springs, vents, salt springs and river sources keep out of the sea.
  Kyle found a hot spring on a stone pillar at sea; springs never checked for the sea, on main too, and the bigger sea made it common.
- Granite domes, the only stream tin near the start, never stand under the wider sea: one that would turns round the start onto land, and its stream may join the lake's river to the sea.
- Cockles, razor clams and beach shells no longer grow in water deeper than they should: the depth was counted only as far as the most allowed, so deeper water passed (on main too).
- Seals find their way back in from a wide shallow or a bay, where they could stay out for good (`HaulOuts.shore_spot`), and a gale's wash is laid on steep beaches too (`Flotsam.wash`).

- The field guide's river mouths page has a first-time tip, shown to a player who carries a paddle or a boat.
- The fishing banks, boulder reefs and lagoons (pull request 1045) fit the wider ocean: lagoons are tried toward the land beside a sea basin, since the open sea's other bearings have no shore, and none lies in a delta.

## Loading time

Laying out a chunk column at the coast took 5.6 ms against main's 5.1 on the seeds measured, within the runs' noise of each other; placing plants there is unchanged in kind.

## Tests

New: `smoke_deltas`, `smoke_river_flow` (follows the current from the start lake to the sea), `smoke_sea_features` (no spring, vent, pond, ford or channel stands in the sea).
Changed for the new land: `smoke_basins`, `smoke_sea`, `smoke_lake_inflow`, `smoke_islands`.
The other sea steps now make their world at a stretch of open, sandy coast (`tests/sea_shore.gd`), since the shore straight in from the sea's middle can now be an island, a rock shelf, a lagoon's pebble bar or a delta.

## Save version

Bumped once: the same seed makes other land, seas and rivers, so old worlds are refused.
