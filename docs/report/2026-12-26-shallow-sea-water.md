# Shallow sea water: no clear blocks, no dark squares

Reported by Kyle, 2026-12-26, with two screenshots: "bad water texture it goes from dark to way too clear here" and "why is the water see through here?" (the aim box reading "Sea" over sand that showed no water).

- **Water that wasn't drawn.** With the tide out, the water shader worked out how much water was left from the mesh's corner depths.
  Those left out the wet half block under a 1.5 m or 2.5 m deep sea, and were a mean with the columns beside it, so a block with up to half a metre of water in it faded to nothing.
  The mesher now writes each water top's own depth in its vertex colour (`ChunkMesher._mark_own`), the corner depths count the half block (`_half_under`), and the shader takes the tide from the block's own depth.
  Both faults are on main; the 2 m tide made them show more often.
- **Dark squares.** They are the shaded sides and shadows of the sea bed's half-metre steps, seen through shallow water that was too clear.
  The sea now clouds over in its first half metre (`sea_alpha`, `sea_cloud` in `water.gdshader`); a thin film over the sand is a little clearer than before.
- Fresh water keeps its look, except that a river or lake bed on a half block counts its last half metre in the depth tint.
- No save change, no texture reads or draw calls added.
- Checks: `smoke_water_look` (the half block counts, each side of a step keeps its own depth), `smoke_sea` (the new numbers).
