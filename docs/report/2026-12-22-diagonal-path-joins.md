# Diagonal path check and corner joints (2026-12-22)

Block asked whether there were any issues with the diagonal paths (packed stone, diagonal paths and golden grain, PR 407; trail look, PR 324; trail wear by place, PR 422).
Branch `claude/project-thread-ga6uoq`. Previews in `diagonal-paths/` in the project files (`diagonal_paths_main_v1.png` before, `corner_joins_before_after_v1.png` after), rendered with the game's own renderer on lavapipe by `_shot_diag.gd` there.

## What the check found on main

- **One-wide diagonals broke into patches (fixed, question 2060).** A path one block wide that runs corner to corner drew as separate patches touching at points, because the frayed edge works from each top's eight neighbours and can't reach across a joint where two tops only touch at a corner.
  Generated game trails step in eight directions (`Trails._downhill`), so every diagonal stretch of one looked like this; a staircase a player walks reads as one band.
- **Chunk corners (fixed).** The mesher's padded block array was filled only from a chunk's six face neighbours, so a top at a chunk's corner saw air where its diagonal neighbour was, and an edit there didn't redraw the chunk across the corner.
  On a diagonal path through a chunk corner one top could fall back to the straight drawing (seen in the probe where two paths crossed), and the frayed edge lost that neighbour; the water's bank shading at a chunk's corner reads the same columns.
- **Fine as it is:** nothing about the diagonal look is saved (it is worked out from the blocks each time a chunk is meshed), co-op clients mesh the same blocks, the codes stay exact in the float UV (below 2^24), and there are no extra vertices or draws; hidden-chunk culling and the joined ground meshes carry the codes unchanged.
- **Limits by design:** paths between about 22 and 45 degrees keep the straight drawing (question 1770, answered (a)), and the drawing turns with a seam at path ends and bends (question 1404).

## What changed

- `blocks.gdshader` `path_edge`: corner joints, written with selects and four fixed corner steps (`corner_joint`, `code_digit`, `wear_pick`) and no whole-number branches or worked-out array indexes, like main's `fragment()` after the AMD driver resets (question 2070). Where a top's two sides at a corner are worn alike and more than it, and the top across the corner is its own ground, the path's band (`BRIDGE_HW` 0.42 m either side of the line through the corner) comes in over that corner; a path top at such a joint keeps the other ground out of the band, so both sides of an edge agree.
  Not yet run on an AMD card (question 2071 asks for a run on Kyle's before this merges).
- Inside corners (Block, question 2061 (b)): where a path bends round a corner (an L-bend or a staircase, the top across the corner the path too), it cuts across the corner by `BEND_CUT` (0.55 m from the corner along its diagonal) in the same `corner_joint` step; a staircase now reads as a diagonal band (`inside_corners_before_after_v1.png`).
- `ChunkMesher._band_mode`: the less worn top at a joint carries the band's diagonal, so the band reads the diagonal drawing; grass keeps its own texture as drawn (the fragment shader no longer mirrors grass for a north-east mark).
- `VoxelWorld._diagonal_edges` and `ChunkMesher._pad`: the snapshot carries the diagonal chunks' edge columns (16 block states each, with a dug block's cells), read without filling a chunk; `_mark_edit` redraws the chunk across a corner column.
- No save change, no new data or art.

## Tests

- `smoke_trail_look`: the grass either side of a south-east and a north-east joint carries the band's diagonal, grass further off and beside a straight path doesn't; a chunk-corner edit dirties the chunk across the corner, the snapshot carries the column and the mesher pads it in.
- Probe: on a corner-to-corner trail through a chunk corner, all 23 tops are now meshed with the diagonal (before: 22, the corner one straight where a second path crossed).
