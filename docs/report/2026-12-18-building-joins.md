# Building pieces join their neighbours (2026-12-18)

Asked for by Block: "Fix the building visuals, and show previews of them."
Branch `claude/project-thread-ff28v5`; visual only (rooms, rain, collision and support still go by whole blocks).

- Wall, door and fence models are fitted to fill their block (`PieceModels.fit`), since the pack models were a few centimetres short.
- The mesher lists each piece with its neighbours, what is over it and what is under each neighbour (`PieceModels.STRIDE` 13), and `BuildingJoins.parts` turns it into the instances to draw.
- Wall panels are stretched on to posts and crossing walls and narrowed at outside corners, so their frames meet cleanly (Block's second round of markup).
- Wall copies fill under roofs: the eave over a wall, the top of a gable, the gable triangle under the eave piece at a corner (third round), and up to a ridge cap's slab (fourth round).
  The cut along the roof's underside is drawn by `piece_clip.gdshader` from MultiMesh custom data.
- A ridge cap set below the roof edges gets a saddle that carries the roof over it, closed at its ends (`ChunkMesher._ridge_saddle`, `_ridge_end`).
- Tests: `tests/smoke_building_joins.gd` (step after `smoke_piece_models`).
- Previews: `building_joins_v1` to `v3` sheets in the project's previews folder.
- Open: questions 580 to 582 (doors beside posts, fill under roof corners, steep gables).
