# Rock shelves and tide pools (2026-12-24)

Asked for by Kyle (question 4957, "all recommended"), one of his coast picks.

- `TidePools`: about 30% of the low coast is a bare rock shelf instead of a sand beach, its seaward part a metre under high water, its landward part level with high water.
- Pools a metre deep in the shelf keep their sea water at low tide (the water shader and `Sea.surface_shift` give them no tide), are salt, and hold bladderwrack, shore crabs and sea lettuce.
- Field guide: a "Rock shelves" paragraph on the sea page.
- Save version 83 (generation changes by the sea, outside the first map).
- Tests: `tests/smoke_tide_pools.gd`; `smoke_sea_life` lets its sea plants stand in the pools.
- Looked at on lavapipe only: at high and low water the pools stay full; needs a look on a real graphics card.
