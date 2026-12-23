# Water flows through a broken beaver dam (2026-12-23)

Block reported that water doesn't flow when a beaver dam is broken: his picture showed the stream standing as a wall of water on both sides of the gap.

- Cause: `WaterFlow` only let water into open blocks at or below the generator's ground (`gen_height`), so a block the stream's own water had stood in (above the bed, at or below the water surface) stayed empty once the dam blocks laid there were taken out.
  The pond behind the dam drained as before (`Dams`); only the gap stayed dry.
  The same held for any block a player placed in a stream and then took out.
- Fix: `WaterFlow.wet_cells` and `unfilled_near` also let water into a block at or below its column's water surface (`VoxelWorld.water_surface`, a dam pool's over it).
  Water still never rises above its own level, so it doesn't climb banks or run down the falls between river reaches.
- Test: `smoke_beaver_dams` now checks that the gap's blocks up to the stream's level fill from the water beside them and the block above them stays open (it failed on main before the fix).

## Raised slabs of water along the banks

Block's second picture showed a drained beaver pond with slabs of water standing a step above the stream along both banks.

- Cause: while the pond stood, `WaterFlow` filled the open upper half of the half blocks on its banks (and any dug hole) from the pond's water beside them.
  Those cells weren't part of the pool, so when the pond drained (`Dams._drain_top` takes back only the whole water blocks it added) they stayed, above the land's own water.
  This happened on main too, whether or not a dam was broken.
- Fix: `Dams._drain_fed` takes the water at the draining layer's height from the pool's columns and the columns beside them, where that height is above the column's water surface, and spreads on through the columns it took water from.
  Bank half blocks fed by the river's own water at that height (a higher reach upstream) keep theirs.
- Worlds played before the fix: loading a save runs `WaterFlow.drain_stranded` over the saved chunks' part blocks and clears a patch of water that touches no water the world made (river, pond, cave pool, standing dam pool) and stands on a bank above lower water; a pond the player dug and closed off away from the stream keeps its water.
- Test: `smoke_beaver_dams` digs a bank block beside the pond down to its lower half, lets the pond's water in and checks the drained pond takes it back (it failed before the fix), then puts the slab back as an old save would have it and checks `drain_stranded` clears it and leaves the stream.
- Probe: breaking every beaver dam in the test world and running water flow and dams for 10 game hours leaves no water above its column's surface fed by a drained pond (before: 84, 176 and 112 cells round the three dams).
