# Build report: far regions' untouched entities let go (2026-12-21)

Fourth step of question 1602 (memory given back as players explore; Block: "work on each of these"); plan in `docs/roadmap/memory-release.md`.

- Every generated tree, plant, stick, stone and fallen log of every region made stayed in the entity manager, its indexes and the views' tile index for the whole session: about 25 MB a region, though nothing reads them hundreds of metres away.
- Now a region further than `keep_m` + 384 m from every player lets go of the ones exactly as the seed made them (`FarEntities`), a column at a time for 1 ms of the shared frame budget, and takes them back through the background join queue once a player is within `keep_m` + 256 m (at once if a player is already inside `keep_m`, as after a respawn far away).
- Nothing is made again from the seed: the generator's copy (`world.generated_entities`) is what they were, so they come back exactly, while building a region again would run its camps, beaver dams, carvings and caves again.
- Kept as they are: anything changed or removed, and fires, camps' storage and traps, which systems step wherever they are.
  The curing pass catches the cells up when a player returns, as it does for any land walked away from; far regions are outside every active area, so nothing stepped them while they were gone.
- Saves: a let-go entity is left out of a save rather than listed as removed (`FarEntities.is_let_go`, a byte per entity of the generator's copy), for the quick autosave too; a load takes every region back first; a new game or a rebuilt world forgets them.
- Co-op: only the host (or a game alone) lets go, through a quiet signal (`EntityManager.generated_unloaded`) that views take like a removal and `NetSync` takes without sending anything; clients keep their own copy of everything.
- Measured (headless, High, new game, walking 2 km east, with steps 1 to 3): 127,000 entities let go in 15 regions; 1,888 to about 1,520 MB after 2 km (1,503 to 1,543 in three runs), boot unchanged (about 1,190 MB).
  Walking back 2 km, the regions came back before the player reached them (none still joining at any stop).
  Against main `77c23c2` before step 1: 1,400 to about 1,190 MB after boot and 2,735 to about 1,520 MB after 2 km.
- Cost: 0.2 ms a frame on average while walking (its own line in the F10 report, "tick: far entities let go"); taking an entity out of the manager and its views costs about three times the comparing, so each column is let go before the clock is read.
  Walk test: worst frame 72 ms, none over 100 ms.
- Checks: `smoke_far_entities` (new step): a region near a player keeps everything; far away its untouched entities go quietly while a changed tree and a fire stay and no column counts as touched; a full and a quick save are the same with them gone and while they join again; they come back exactly; letting go a little each frame gives the same; a player inside the region takes them back at once; and a load with them let go gives the saved world.
- Next (step 5): the generator's copy itself (about 5 MB a region, 138 MB after 2 km) could be kept packed for far regions.
