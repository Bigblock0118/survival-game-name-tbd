# Chunk streaming and active areas (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Chunk streaming (phase 2 step 2, first draft): `ChunkRenderer` meshes only chunks within the view distance of its `focus_node` (the local player) and frees far ones; `EntityViews` draws trees and scatter in 64 m tiles (`TILE`) around its `focus_node`, rebuilding only changed tiles, nearest first for `TILE_BUDGET_US` a frame (without a focus node, as in tests, both draw everything); art-pack models near the camera (`_rebuild_models`, within `MODEL_FAR_M` and the reach of their hand-over) are rebuilt from a spatial query when the camera has moved `MODEL_REFOCUS_M`.
  The tiles hold every plant's sprite and every ground item's shape whatever the camera's distance, and are not rebuilt as it moves: the shaders hand over between a model and its sprite or shape by distance (see "Plants and ground items fade" in `docs/design/textures-and-models.md`; asked for by Block, 2026-12-19).
  The authority's curing pass and floating items run only in `ActiveArea` (64 m cells within 192 m of any player); a cell out of range catches up on the hours it missed when a player returns (`cell_cured`, `cure_total`, saved).
  Old game trails are laid per cell as players first come near (`Trails` `seeded_cells`), one cell a frame (`Trails.seed_some` from `tick`, after filling the columns its trails cross a few at a time in the background, `VoxelWorld.prefill_start` / `prefill_poll`; heights read through `Trails.heights`), without marking chunks as changed by a player (`Trails.lay_generated`), and laid again on a column the generator fills (`VoxelWorld.on_filled` → `Trails.restamp`; the save's trails load before the world is filled); grass creeping back (`PlantSpread.creep_grass`) doesn't mark chunks either.
  While a background fill runs, anything that would add a chunk (`VoxelWorld._chunk_raw`) or write the generator's column data (`set_column`, `WorldGenerator._columns_done`) first waits for it (`prefill_poll(true)`), because the fill workers read those dictionaries and a dictionary that grows under them can crash the game (found 2026-12-18 in the crash check before the copper playtest).
  Natural changes to the ground in a chunk no player changed go through `Trails.lay_generated`, which writes with `VoxelWorld.quiet_edits` (not logged for water, dams or regrowth; `edit_count` unchanged).
  The authority's spread curing pass (`_cure_pass(true)` every 5 s) only marks the hours each active cell owes; `Gathering.cure_some` steps three owed cells a frame (`cure_now` still steps every cell at once, for tests and time skips).
  Cold, empty fire pits are skipped by `Fires.step_all` (`Fires.idle`).
  `surface_block_y` skips empty chunks.
  Anything new that steps every entity should go through `ActiveArea` or a spatial query (`within_xz`, `ids_in_square`), not a scan of all entities.
  Every entity type is indexed (`EntityManager.typed`/`of_type`).
  `WorldGenerator` builds biome layers (lowland forest, open plains, conifer hills with thin soil) and ponds in hollows; each river reach, stream and pond has its own water level.
  Fords keep clear of stream mouths.
  The generator's plant placement finds nearby trees through a grid (`_near_trees`), not a scan of every tree.
