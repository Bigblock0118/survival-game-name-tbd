# Path block sides (2026-12-22)

Asked for by Kyle while playtesting: the side of a trail or packed earth block at a step was plain dark dirt with a hard edge, unlike a grass block's side with its green fringe, so a path's edge looked cut off.
Kyle picked the worn fringe from three options, after in-game previews (`path-edges/` in the project files).

- Trail earth sides: dug dirt below, a band of the trail's paler, dustier earth along the top, a few roots, and a sparse, patchy strip of dry, flattened grass hanging over the lip.
- Packed earth sides: dug dirt below, a thin pale crust along the top with a few pebbles pressed into it, fewer roots, no grass.
- Half-height steps show the top of the side texture (`blocks.gdshader` shifts a half block's sides up half a block), so the band reads on 0.5 m steps too.
- Drawn by `tools/ground/trail_side_textures.py` from the game's own dirt and path top textures; listed in `data/textures.json`.
- No shader, mesher or save change; trodden grass keeps the grass side.
- Smoke check: trail and packed earth sides have their own textures, not dug dirt's (`tests/smoke_trail_look.gd`).
