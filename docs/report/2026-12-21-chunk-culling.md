# Hidden chunks and the voxel measurements (2026-12-21)

Questions 1621 (measure first) and 1623 (build the face-connection search now), both answered by Block on cards, 2026-12-21.
Branch `claude/chunk-culling`, on top of the ground groups branch (`claude/project-thread-wa87b7`, PR 411).

## Question 1621: the three measurements

Lavapipe, High, the start spot of a new game, after the world settled (2,445 chunk meshes).

- **Greedy meshing.** 1.18 M opaque quads; 476,738 of them (40 %) are whole 1 m faces of full blocks with one colour.
  Merging those into rectangles of the same texture variant removes 3.0 % of all quads; merging regardless of variant (which would change the look, since each block picks its variant by place) removes 22.5 %.
  Both are under the third Block set (question 1622), so greedy meshing is not built.
- **Hidden chunks.** From the start spot 771 of the 2,445 chunks with a mesh can't be seen (no line of sight reaches them through open space), with 619 k of their 2,398 k triangles (26 %); 306 of the 771 are in joined ground groups.
  An earlier count with the usual one-visit search said 30 % of the chunks in view; the search built here visits a chunk again when that could reach more, so it hides fewer.
- **Chunk mesh video memory.** The chunk meshes hold 162 MB (video memory 592 MB with them, 430 MB with them let go; buffers 272 to 110 MB).

## Question 1623: what was built

- The mesher works out which pairs of a chunk's six faces open space joins inside it (`ChunkVisibility.faces_of`, 15 bits, on its worker thread); a chunk it skips is open all through when all air and shut when all opaque.
- `ChunkCulling` hands the bits of the chunks around the camera (out to the view distance) to a worker thread as one packed grid when the camera enters another chunk, or at most once a second while chunks change; the search (`ChunkVisibility.search_grid`) steps from chunk to chunk only through faces a chunk joins and never back against a direction already gone, and returns the chunks whose state changed.
- A chunk it doesn't reach has its node drawn for shadows only (`SHADOWS_ONLY`): it leaves the passes that draw what the camera sees and still casts the same shadows.
  The chunks next to the camera's own always count as seen.
- Chunks inside a joined ground group stay in the group's mesh.
- `ChunkRenderer.cull_hidden = false` turns it off.

## Measured

| View (High, ground only) | draws on | draws off | triangles on | triangles off |
|---|---|---|---|---|
| 1 | 574 | 588 | 1.14 M | 1.15 M |
| 2 | 514 | 665 | 1.69 M | 1.81 M |
| 3 | 474 | 652 | 1.28 M | 1.40 M |
| 4 | 916 | 954 | 1.77 M | 1.80 M |

- Whole scene, same views: 1,452 / 1,484 / 882 / 1,524 draws with it, 1,466 / 1,635 / 1,060 / 1,562 without.
- Pixels, ground alone, on against off in the same paused view (960 x 400): no pixel differed in three views; in the fourth 160 did, all but one in the water (whose animation alone changed 140 between two shots) and that one by 2 of 255.
- Cost: `faces_of` 1.3 ms of the mesher's 7.9 ms a chunk on the worker threads; the main thread's part shows in the F10 report as "chunk meshes: hidden chunks", 0.06 ms a frame on average while sprinting (walk test, High), 2.4 ms at worst.
- Walk test High: average 27.8 ms, 4 frames over 100 ms (passes); Low on 2 threads: 21.1 ms, 2 frames (passes).
- The gain at the surface is small because most hidden chunks are inside joined groups or behind the camera anyway; in caves and mines it is larger.
  Leaving hidden chunks out of the group meshes would cut up to a quarter of the ground's triangles but needs a shadow-only copy for their shadows: question 1552.

## Tests

- `tests/smoke_chunk_culling.gd` (`smoke_chunk_culling`): face connections of an open, a solid, a tunnelled and a pocketed chunk; the search stops at a wall of shut chunks and reaches every open one; the changes between two searches; a chunk walled in by rock two chunks deep is drawn for shadows only, drawn with the camera inside it, drawn with culling off and drawn again once the rock opens; the renderer keeps the mesher's face connections.
