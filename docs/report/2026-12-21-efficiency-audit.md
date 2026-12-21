# Efficiency audit against the plans still to build (2026-12-21)

Asked for by Block (2026-12-21): "Check the code for anything we can do more efficiently taking into account the future plans that still need implementation."
This is an audit and a ranked list, not a refactor: no game code changed on this branch.
Block picks what gets built; the choices are questions 1600 to 1604 in `docs/questions/q1600-efficiency-audit.md`.

## How it was checked

- Plans still to build, read from `ROADMAP.md` and `docs/roadmap/`: bronze and iron (alloying, forging, bloomery airflow, powered blowers), kinetics and industry in the spirit of Create, farming at scale (ard or plough with draft animals, irrigation), husbandry depth, the endless map and long sessions, and full co-op last (dedicated server, 2 to 8 players, streaming).
- Performance target (Block, 2026-12-21): an RTX 2060-class card runs Medium to High; Kyle's RX 5600 XT (6 GB) is the measure, so video memory and GPU time count as well as frame time.
- Earlier passes read first so nothing here repeats them: the two code reviews (2026-12-18), the code health notes, the hitch, stutter and lag passes, the shared frame budget, the grass triangle cut and the draw call pass (the draw call thread still owns chunk mesh merging and log meshes, questions 1550 and 1551).
- Measured on main `8678361` with throwaway probes (never committed): a new game booted headless at High, standing, then walked in a straight line; a 4-core 2.1 GHz cloud CPU with no GPU, so times compare parts with each other and don't predict frame rate on a gaming PC.

## Ranked list

Payoff, effort and risk are rough: S, M or L.
"Do now" means cheap and useful today; "before X" means it gets expensive once X is built on top of it.

| # | What | Payoff | Effort | Risk | When |
|---|---|---|---|---|---|
| 1 | Pens are flood-filled again for every kept animal every game hour | M now, L with herds | S | Low | Do now |
| 2 | Power networks are worked out again after any entity anywhere is added or removed | L for kinetics | S | Low | Do now (before kinetics) |
| 3 | The curing pass steps every entity near players every 5 s, though almost none change | M now, L with farms and storage | S then M | Low then medium | Step 1 now, step 2 before farming at scale and metal processes |
| 4 | Memory grows by about 60 MB for every region built and is never given back | L for long sessions | M to L | Medium | Before a wider playtest or long sessions |
| 5 | Autosave compares every generated entity on the main thread (112 ms) | M | S to M | Low | Do now |
| 6 | Built tree far views use about 300 MB of video memory, uncompressed and without mipmaps | M for 6 GB cards | S | Low (look check) | Do now, with a preview |
| 7 | Co-op sends every change to every player, whole | L for full co-op | L | Medium | Before full co-op |
| 8 | A new placed system touches about 13 shared files | M (fewer conflicts) | M to L | Medium | Before the bronze and iron wave |
| 9 | Turning parts are spun one node at a time in GDScript | M for kinetics | M | Low | Before kinetics |
| 10 | Animal lookups scan every animal, some once per animal | S now, M with big herds | S | Low | Later, with husbandry depth |

## 1. Pens flood-filled for every kept animal, every game hour

- `Husbandry.step` (from the curing pass) calls `Husbandry.pen_of` for each kept animal once a game hour (2 real minutes).
  `pen_of` flood-fills the ground up to `pen_max_cells` (400), testing each cell for land and barriers, then looks for water, cover and vessels.
- Measured: 16.9 ms for one call on open ground (it fills all 401 cells before it gives up); a big closed pen costs about the same.
- Every animal in the same pen is in the same 64 m curing cell, so they all run in one frame: 10 kept animals in a big pen is a hitch of about 170 ms every 2 minutes, and herding (`Herding`, the pen check) calls it too.
  `_breed` then scans every animal in the world and looks each one up in the pen's cell list with `Array.has` (a linear search).
- Fix: work out each pen once per curing pass (keyed by the cell it starts from) and keep it until a block or a pen piece changes; keep the pen's cells in a Dictionary.
  Same outcome, no change to how pens play.

## 2. Power networks rebuilt after any entity change anywhere

- `DriveTrain.nets` keeps the networks until `EntityManager.adds_removes` changes, but that counter goes up for every entity added or removed anywhere: a background region joining, a dropped item, a blood drop, an animal spawning.
- Measured standing still after boot: 8,400 to 14,900 adds and removes per 300 to 600 frames, so about every frame while new land is being built.
- Rebuild time with synthetic line shafts: 200 shafts 2.1 ms, 1,000 shafts 22 ms (it grows faster than the count).
  Today only the curing pass and the views (every `RATE_S`) ask, so it is small; a Create-style factory asked every frame would not be.
- `FireSpread.wild_fires` uses the same counter (cheap today: about 50 fires).
- Fix: a change counter per entity type in `EntityManager` (`type_version(t)`), and `DriveTrain` keyed on its three node types; later, join or split only the network a piece touches.

## 3. The curing pass steps everything near players

- Every 5 s, `Gathering.cure_all` marks the 39 cells of 64 m within 192 m of a player as owed, and `cure_some` steps 3 cells a frame: every entity in them goes through `cure_entity`.
- Measured, one normal pass at spawn: 5,033 entities stepped in 22 ms (1 to 2 ms a cell, so 1 to 2 ms on each of about 13 frames every 5 s), and **none of them changed**.
  By type: items 16.0 ms over 977 (about 16 µs each, mostly generated sticks and stones running ember, pottery, raider, husbandry, curing and spoilage checks), plants 3.4 ms over 2,606, trees 2.3 ms over 1,274 (trees have no step at all; the time is the lookup and the `match`), logs 0.2 ms over 106.
- Everything still to come adds to this sweep: crops in fields, kept herds, food in storage, workpieces, machines, bronze and iron processes.
  `FloatingItems.step_all` scans every item in the same area each float step the same way.
- Fix, step 1 (small): keep, per cell, only the entities that can change by themselves (no trees; no items whose kind never cures, spoils, dries or floats), updated as entities are added, changed or removed.
- Fix, step 2 (before farming at scale and metal processes): each stepped entity says when it next needs a step (a crop's next stage, a rack's dry time, a furnace's next heat step), and the pass steps only what is due, catching up by hours as now.
  This is the larger change and has to keep the same catch-up results; the smoke test's curing, spoilage, farming and husbandry checks cover it.

## 4. Memory grows with every region built

- The world is endless, and nothing of a region is dropped once it is built, apart from the chunk columns' blocks far from players.
- Measured (static memory, headless, so no video memory in it): 1.7 GB after boot (11 regions, 84,000 entities), then 2.1, 2.4, 2.6 and 2.9 GB after each 460 m walked (18, 22, 26 and 30 regions, 245,000 entities): about 60 MB for each 512 m region built.
- What could be freed after walking about 950 m (184,000 entities, 22 regions):
  - generated entities more than 400 m from the player: 207 MB (they are made again from the seed, and saves keep only the changed ones);
  - the second copy of every generated entity that saves compare against (`VoxelWorld.generated_entities`): 103 MB;
  - the generator's column data for 22,090 columns no longer filled: 147 MB;
  - 20,658 empty chunk objects of unloaded columns: 23 MB.
  About a third of the growth per region is named this way; the rest (generator caches, entity indexes, views) still needs splitting the same way before it is worked on.
- The minimum spec is 16 GB of RAM; at this rate an afternoon of exploring reaches several more gigabytes, and a dedicated co-op server with players far apart grows faster.
- Fix: unload a far region's generated entities (keeping the changed ones as saves already do) and make them again when a player comes back; compare against the generator's output by region instead of a second copy; free far column data and chunk objects.
  It touches saves, entity ids, `EntityViews` and co-op mirroring, so it is the riskiest item here: question 1602.

## 5. Autosave on the main thread

- `SaveSystem.snapshot` took 112 ms here although only 1 chunk and 51 entities were saved: `GeneratedEntities.to_save` first joins every region still joining, then compares every generated entity with its baseline (84,000 of them, split over worker threads).
- It grows with the land walked over (about three times as many entities after 2 km), and Block's F10 run already showed a 70 ms autosave hitch.
- Fix: compare only entities in cells that were ever stepped (`cell_cured`) or near a player (the only places anything changes without a signal), plus the signalled changes; write the compressed file on a worker thread from the finished snapshot.
- Related, already answered: save wipes on every version bump are accepted during development (question 734, Block); carrying players into a fresh world stays an idea for before a wider playtest.

## 6. Tree far-view textures

- The 24 far-view pictures of the built trees (`assets/models/trees/impostors/built/`, pine, spruce, elm and yew, albedo and normal) are imported lossless (`compress/mode=0`) with no mipmaps: about 298 MB of video memory, about 12 MB each.
  The pack trees' far views (birch and oak) are VRAM-compressed with mipmaps.
- `tree_impostor.gdshader` asks for `filter_linear_mipmap_anisotropic`, but with no mipmaps a far tree a few pixels wide samples the full 2,048-pixel picture: more GPU memory traffic, and shimmer.
- VRAM-compressed with mipmaps (alpha coverage kept, normal maps imported as normal maps) they take about 99 MB.
- Kyle's runs at High used 6.8 to 7.3 GB of video memory on his 6 GB card (2026-12-20, before the grass and draw call cuts), so this is about 200 MB of headroom on the card that is the measure.
- Only the import settings change, but compression changes the look slightly, so it needs a before and after picture for Block (question 1601) and a word with the draw call thread, which is working on the same views.

## 7. Co-op before full co-op

- `NetSync` sends every change to every client wherever it happens; only animals are limited to players within 256 m.
  Full co-op plans 2 to 8 players on an endless map, so players far apart pay for each other's land.
- A changed entity is sent whole (252 bytes on average); a one-cell dig sends its whole chunk (about 7 KB before compression).
- The whole trails state is sent again whenever it changes, checked every 4 s: 44 KB at spawn, and it grows with the land walked.
- Starting a host hashes every entity (131 ms at 84,000; it grows with the land walked) and keeps a hash per entity; the sweep then re-hashes 700 entities each tick to catch changes made without a signal.
- Fix (before full co-op): send each client what is in its own active area, trails and chunk edits as deltas, and skip hashing untouched generated entities.
  Trail deltas could come sooner, as a small branch.

## 8. Cost of adding a system

- The waterwheel mill (pull request 366) changed 13 existing script files besides the smoke test, most by 2 to 15 lines: `EntityManager.aabb_of`, `EntityViews`, `VoxelItems`, `Crafting`, `CraftChoices`, the curing `match` in `Gathering`, `Interactions`, `PlaceUses`, `RightClick`, `TakeUp`, the two target hint helpers and `Units`.
  `GameAuthority._swing_entity` is still a chain of type tests.
- Each of those shared lines is a place where two branches conflict, which has cost this project many merges.
- Fix: a small registry where each placed system lists its type and its hooks (step, swing, interact, place, take up, box, view, hints) in its own file, and the shared dispatchers loop over it; a new bronze, iron or industry system would then touch one or two shared files.
  The order of the existing `wants -> use` chains matters, so it would move one dispatcher at a time with the smoke test green after each: question 1603.

## 9. Turning parts

- `DriveViews.process` turns every visible shaft, gear and pulley node with `rotate_object_local` in GDScript every frame, and each piece is its own mesh.
- Fine for a mill and a few machines; a factory of hundreds of turning parts would cost main-thread time and draws.
- Fix (before kinetics): turn them in the vertex shader from a per-instance rate and phase (`instance uniform`, like the shared materials rule in `CLAUDE.md`), so the CPU sets them only when a network's speed changes.

## 10. Animal lookups

- `Animals.step_all` calls `EntityManager.typed("animal")` every frame, which sorts every animal id and builds a new list.
- A herd alarm (`AnimalGroups.alarm`), herd membership, breeding and herding each scan every animal; an alarm runs for one animal and checks all others.
- Fine at the 47 to 61 animals measured here; with large kept herds and draft animals, an index per herd and per pen keeps it flat.

## Checked and fine for now

- `GameData` loads and checks all data in 153 ms.
- CI takes about 5.5 minutes on the wall clock (4 smoke shards of 3.6 to 5.3 minutes and the 2-minute walk test); each shard repeats the shared setup, so rebalancing or a fifth shard can wait until a shard passes about 8 minutes.
- The join snapshot is small (84 KB raw, 12 KB compressed at spawn).
- `game_authority.gd` is 1,074 lines and forwards to helpers as planned; the large files are `entity_views.gd` (2,415), `tall_grass_view.gd` (2,140), `game_data.gd` (1,915), `world_generator.gd` (1,706) and `voxel_world.gd` (1,576).
