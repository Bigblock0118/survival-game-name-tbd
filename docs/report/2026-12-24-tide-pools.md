# Rock shelves and tide pools (2026-12-24)

Asked for by Kyle (question 4957, "all recommended"), one of his coast picks.

- `TidePools`: about 30% of the low coast is a bare rock shelf instead of a sand beach, its seaward part a metre under high water, its landward part level with high water.
- Pools a metre deep in the shelf keep their sea water at low tide (the water shader and `Sea.surface_shift` give them no tide), are salt, and hold bladderwrack, shore crabs and sea lettuce.
- Low sea cliffs on about 40% of the rocky shore (5 to 12 m, a rock foot ledge, 2 m of sea at the foot), with sea caves cut into them at high-water level (`Caves._sea_caves`): sea water on their floor that floods at high tide and bares at low.
- Field guide: a "Rock shelves" paragraph on the sea page.
- Save version 87 (generation changes by the sea, outside the first map).
- Tests: `tests/smoke_tide_pools.gd`; `smoke_sea_life` lets its sea plants stand in the pools.
- Looked at on lavapipe only: at high and low water the pools stay full; needs a look on a real graphics card.

Save version: 86, main's next number when this was merged with main (hold no numbers, Block, question 4600); the pull request that merges later takes the next one again. Why it changes: rock shelves, tide pools, low sea cliffs and sea caves along the sea's rocky shores (asked for by Kyle, 2026-12-24, question 4957: some stretches of beach become bare rock with pools of sea water, weed and shore crabs in them; generated terrain and entities by the sea change).
