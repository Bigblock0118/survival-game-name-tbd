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
4. **Far regions' untouched generated entities (built, branch `claude/memory-far-entities`):** the trees, plants, items and fallen logs of a region more than `keep_m` + 384 m from every player that are exactly as the seed made them are let go from the entity manager and its views (`FarEntities`, a column at a time from the shared frame budget), and join again through the background join queue once a player is within `keep_m` + 256 m (at once if a player is already there, after a respawn).
   They aren't made again from the seed: the generator's copy (`world.generated_entities`) is what they were, and building a region again isn't repeatable (camps, beaver dams, carvings and caves would run again).
   A changed or removed one stays as it is, fires, camps' storage and traps (stepped wherever they are) stay, a save leaves the let-go ones out (`FarEntities.is_let_go`), a load takes all of them back first, and the co-op host lets go without telling clients (who keep their own copy); clients don't let go.
   After 2 km: 127,000 entities let go in 15 regions, 1,888 to about 1,520 MB (1,503 to 1,543 in three runs); walking back, the regions come back before the player reaches them.
5. **The baseline copy (in step 6):** `world.generated_entities` keeps every generated entity of every region made so a save can compare (about 5 MB a region, 138 MB after 2 km); a far region's slice could be kept packed like the column data, unpacked for a save, a load or taking the region back.
6. **Far regions stowed whole (question 91008, answered by Block on 2026-12-26: built as its own pull request after pull request 910; first draft on main (pull request 930)):** a long straight trip still grew memory about 140 MB for every 1,000 blocks on main `06b02c9b` (headless, Medium, 4,000 blocks east at 20 m/s), never given back until a reload.
   What grew: the seed's copy of the let-go trees and plants (about 60 MB per 1,000 blocks), empty chunk objects left by columns dropped while fill workers ran (28), the placement caches of columns beside regions never made (20), packed column data (18) and empty entity buckets (4).
   Now a region further than `keep_m` + 512 m from every player is stowed whole (`FarLand`): its let-go entities' seed copies, packed column data and placement caches are written to a file in the user folder and come back before a player comes near; empty chunk objects and buckets are dropped as they appear, and a load leaves far regions let go.
   After 8,000 blocks memory ended about 130 MB above the start (`docs/report/2026-12-26-far-land.md`).
7. **A co-op client's land (question 93001, answered by Block on 2026-12-27: (b), the land's data first, in its own pull request; first draft on branch `claude/project-thread-7izv52` (pull request 963)):** a joined client stepped nothing far, so on a long trip it kept every column it filled and all their column data, about 270 MB for every 1,000 blocks in a headless probe (4,000 blocks east at 20 m/s, keep distance 352 m, no views).
   Now a joined client drops filled columns no player changed, packs far column data and stows far regions' land as the host does, by every player it knows of (`ReplicaAuthority._make_land_ahead`): the same trip grew about 160 MB per 1,000 blocks, with the filled columns held at about 800 to 950 instead of 8,160 (`docs/report/2026-12-27-client-far-land.md`).
   What still grows is the client's generated entities and their seed copies (240,000 entities after 4,000 blocks), which it never lets go: option (a) of question 93001, not built and not asked for yet.
