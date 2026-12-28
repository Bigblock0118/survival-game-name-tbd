# Tide pools stay full at low tide (2026-12-28)

Asked for by Kyle ("can we make tide pools stay full when the tide goes out"), with a picture of a pool standing empty at low tide.

- The pools were meant to keep their water already (question 4957), and their water was still there: it was drawn at the sea's low level, under the pool's floor.
- Cause: the water shader read the tide from the flow map, which follows the player. After a fast trip the map lags behind, and past its edge all water at the sea's height was taken for the open sea. A cliff beside a pool also drew it down, since the map is read smoothed.
- Now the mesher marks a pool's water in the vertex colour's blue, and the shader keeps marked water at its own level whatever the map holds.
- The game itself also counted a few pool edges as dry, because it asked by the exact point's distance to the shore instead of the block's; it now asks the block.
- No save change.
- Tests: `tests/smoke_tide_pools.gd` checks every pool at the lowest tide out to its corners, and that the mesher marks the pools' water and no other.
- Looked at in software rendering with the map left behind on purpose, and on a real graphics card by Kyle in a test copy: a tide pool at low tide was full.
