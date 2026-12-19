# Second code review: nearby lookups, animal and fire cost, co-op checklist, save message (2026-12-18)

Block pasted an outside review of the code and chose to build all of its recommendations, with the file splits last (they wait for open pull requests that edit the same files).
Branch `claude/project-thread-72mfio`; open questions 730 to 734 in `docs/questions/q730-second-code-review.md`.

## Checked first

- Already done or out of date: `game_authority.gd` is split into helpers (969 lines); the smoke test already fails if a `request_*` is missing from `ReplicaAuthority.FORWARDED`; idle fire pits are skipped, wild fire has a cap (`max_burning`) and wild animals a per-player cap (`max_near`).
- Still true: `world_generator.gd` and `entity_views.gd` are the biggest files (the splits, next); saves are refused on every version bump; there was no written list of host-only systems.

## Bug fixed

- `EntityManager.near()` looked only one 8 m bucket around a spot, so any radius past about 8 m silently missed things.
  Wolves (sense 45 m) and foxes (25 m) found prey only 8 to 16 m away, scavengers and animals walking into traps or food stores looked 8 to 16 m instead of 30 m, a guard dog covered about 8 m of its 12 m, and a large room's heat could leave out fires far from the corner it measured from.
  It now looks as far as the radius needs; small radii look at the same buckets as before.
  Question 730 asks whether to keep the predators' numbers now that they apply.

## Shared lookups

- Seven systems each asked "is a fire near" their own way (five different stage tests).
  They now use `Fires.fire_near`, `fires_near`, `warmth_near` and `light_within` with named stage sets (`Fires.LIT`, `WORKING`, `FLAMING`), each keeping the meaning it had (question 731 asks whether to unify them).
- `docs/design/near-checks.md` lists the canonical distance, reach, fire heat and fire light helpers; `CLAUDE.md` points new code at it.

## Cost as counts grow (measured on a 4-core 2.3 GHz cloud machine, headless)

- Animals near a player: each cost about 0.24 ms a frame, almost all of it walking the line of sight for cover every frame.
  The cover answer is now kept per animal and player until either moves 0.5 m, a block changes or a game second passes (`AnimalSenses.cover_kept`), and animals read wild fires from a list kept until an entity is added or removed (`FireSpread.wild_fires`) instead of searching the ground.
  60 animals round a player: 14.6 ms a frame before, 4.8 ms after; 20: 4.7 ms before, 1.5 ms after.
- Grass fire: each burning spot cost about 0.38 ms a game minute, now about 0.26 ms (flammable blocks read from a table by state, `FireSpread.flammable_states`, and `VoxelWorld.surface_block_y` reading chunk arrays straight, about twice as fast, which tall grass and others use too).
  At the cap of 300 that is still about 80 ms every game minute (2 real seconds): question 732.
- Kept animals far from every player: about 27 µs each a frame (200 cost 5.5 ms): question 733.
- 40 lit camp fires: about 1.3 ms a game minute, fine.

## Co-op and saves

- `docs/design/coop.md` now lists everything that runs only on the host and a checklist for a new system.
- A save from another build says which save version it is, which this build reads, and what to do (`SaveSystem.version_error`); a co-op client on another build is told so before the host's world is sent.
  Question 734 asks whether to keep player progress across world changes.

## File splits

- `world_generator.gd` 2,181 to 1,558 lines: the entities each chunk column is generated with (trees, sticks, cobbles, chert, plants, marsh and shallows plants, deadfall, cave finds) moved to `GenPlacement` (`scripts/world/gen_placement.gd`), static functions given the generator.
  A SHA-256 hash of all 30,814 generated entities on the test world is the same before and after.
- `entity_views.gd` 2,642 to 1,858 lines: fire, wild fire and set-down light meshes moved to `FireMeshes`, travois and sledge meshes to `HaulerMeshes`, vessels, placed storage, the raised cache and racks to `StorageMeshes`, each given the `EntityViews` like `PieceMeshes`.
- Nothing plays or looks different; callers outside the files (`Camps`, the smoke test) were updated in the same branch.

## Tests

- `tests/smoke_review_two.gd`: `near()` past 8 m in id order, the fire-near stage sets, warmth and light, a wolf sensing a deer at 36 m, the save version messages, `surface_block_y` against a walk down 289 columns, kept cover updating when a wall goes up and comes down, the wild fire list and an animal fleeing a new wild fire.
