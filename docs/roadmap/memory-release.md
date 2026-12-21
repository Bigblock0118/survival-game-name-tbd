# Memory given back as players explore

Question 1602 of the efficiency audit (`docs/report/2026-12-21-efficiency-audit.md`), answered by Block on 2026-12-21 ("work on each of these"): option (a), split the growth by cause, then give back what far land holds, with the look and saves unchanged.
Built in small pull requests, one cause at a time, biggest and safest first.
The minimum hardware tier has 8 GB of memory (`docs/roadmap/hardware-targets.md`).

## Where the memory goes

Measured on main `2932a82` (headless, High, a new game, then walking 2 km east in four legs of 460 m; static memory, so no video memory in it):

- 1,600 MB after boot (10 regions, 76,000 entities), then 2,194, 2,515, 2,718 and 2,887 MB after each leg (29 regions, 238,000 entities).
- Freed one at a time at the end of the walk:
  - the generator's cached trees and clumps (`WorldGenerator._tree_cache`, `_clump_cache`): 625 MB;
  - the entity views (`EntityViews`, all of it): 589 MB, not yet split;
  - generated entities more than 400 m from the player: 273 MB, plus 95 MB of their indexes;
  - the second copy of every generated entity that saves compare against (`VoxelWorld.generated_entities`): 138 MB (275 MB once the tree cache, which shares its trees, is gone);
  - the generator's column data for columns not filled: 184 MB;
  - chunk objects of columns not filled: 43 MB.
- Left after freeing everything above plus all chunks, columns and entities: about 500 MB of shared meshes, textures and tables (`Engine` metadata, about the same at boot).

## Steps

1. **Placement caches (built, branch `claude/project-thread-zaz3rr`):** a finished region drops the cached trees and clump stands of the columns that every region able to read them has made (`GenPlacement.drop_settled`); the others wait for their neighbour region, so entities come out exactly the same.
   After the same walk: 1,430 MB after boot (was 1,600) and 2,387 MB after 2 km (was 2,887); the caches hold 61 MB instead of 625 MB.
2. **Entity views far away (built, branch `claude/memory-far-nodes`):** of the views' 589 MB, the nodes of logs, stumps, fire pits and traps were the part that grew: one for every one in the world, 5,748 after 2 km (about 135 MB, nearly all generated deadfall logs out of sight).
   Those further than the view distance are now parked without a node and made when their tile comes into range (`FarNodes`): 434 nodes after the same walk, about 120 MB less.
   The views' tile index of every tree, plant and item (`_tile_ids`, `_id_tile`, 34 MB) shrinks with step 4; the other ~400 MB is the same at boot (shared models and materials).
3. **Column data and empty chunk objects of columns not filled (built, branch `claude/memory-far-columns`):** 227 MB after 2 km.
   Column data further than `keep_m` + 256 m from every player, not filled and not readable by a region still to be made, is kept compressed (`VoxelWorld.pack_far`, a little each frame from the shared budget) and unpacked in place the first time anything reads it again (`VoxelWorld.column`); those columns' empty chunk objects are let go.
   After 2 km: column data 193 to 59 MB, chunk objects 44 to 17 MB; 24,500 of 30,500 columns packed, about 50 read again during a walk test.
4. **Far regions' untouched generated entities and the baseline copy:** about 500 MB; unloaded with their region and made again from the seed when a player comes back, keeping changed ones as saves do.
   Touches saves, entity ids, views and co-op mirroring; builds on the quick autosave's list of touched columns (pull request 382).
