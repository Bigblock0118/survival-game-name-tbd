# Water pours down ledges at steps (2026-12-23)

Asked for by Kyle (2026-12-23), with a screenshot of a stream step whose upper water ended in a flat slab with the gravel bed showing under it: "the water is just hanging on there".

- Cause: a water side face reached only `WATER_DROP` (0.12 m) below its own block, and only when water lay right under the open side.
  Where the upper reach stands on a bed half block or a raised bed and the water beside it is a block or more lower, the ledge's face showed between the two surfaces.
  The generated test world has such steps beside most stream springs (2 to 8 open faces each); the big waterfalls had none, since their sheet column stands full of water.
- Fix (`ChunkMesher._curtain_cells`, `_curtain`): the side face carries on down the ledge, cell by cell, to the lower water (at most `CURTAIN_MAX` cells, 1.5 m), a centimetre off the ledge so it doesn't flicker against it.
  It is drawn only where the drop ends on water, never down to dry ground.
  Mesh only: no save or generation change.
- Checks: `tests/smoke_water_curtain.gd` (a whole block and a half block drop, and none to dry ground).
- Not done: a drop deeper than the chunk's one block of padding below a chunk's bottom layer still stops at the chunk edge (rare).
