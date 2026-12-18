# Moving water, water look and fords (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Moving water (first draft): the river and streams have a current (`VoxelWorld.flow_at`) that carries swimmers and floating wood or fibre items (`FloatingItems`); you swim with `Swimming` (float, Space up, Ctrl down, pull out at banks), hold your breath under water and can drown; water fills empty blocks the player opens beside or under it (`WaterFlow`), never rising above its level.
  Water is drawn by `water.gdshader` (Block's water look, first draft): a depth tint from each top corner's depth and bank share (the mesher's water UVs, `ChunkMesher._water_corner`), noise ripples drifting with the current from a flow map (`ChunkRenderer.refresh_flow`, rebuilt 2 ms a frame while playing, only for regions over its window: RG the current, B white water where the surface steps down, `white_water`, or the world's `spill_at` where it exists), shore foam, foam streaks in fast water and white streaks down falling faces; a `flow_changed` signal from the world (dams) rebuilds the flow map.
  A fifth of bank and ford cobbles are chert nodules (`WorldGenerator.BANK_CHERT`).
  Placement rules read `VoxelWorld.wdist` (distance to the nearest water).
