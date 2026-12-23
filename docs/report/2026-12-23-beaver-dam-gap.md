# Water flows through a broken beaver dam (2026-12-23)

Block reported that water doesn't flow when a beaver dam is broken: his picture showed the stream standing as a wall of water on both sides of the gap.

- Cause: `WaterFlow` only let water into open blocks at or below the generator's ground (`gen_height`), so a block the stream's own water had stood in (above the bed, at or below the water surface) stayed empty once the dam blocks laid there were taken out.
  The pond behind the dam drained as before (`Dams`); only the gap stayed dry.
  The same held for any block a player placed in a stream and then took out.
- Fix: `WaterFlow.wet_cells` and `unfilled_near` also let water into a block at or below its column's water surface (`VoxelWorld.water_surface`, a dam pool's over it).
  Water still never rises above its own level, so it doesn't climb banks or run down the falls between river reaches.
- Test: `smoke_beaver_dams` now checks that the gap's blocks up to the stream's level fill from the water beside them and the block above them stays open (it failed on main before the fix).
