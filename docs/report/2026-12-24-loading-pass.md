# The loading pass: worlds load in about half the time (2026-12-24)

Asked for by Kyle (2026-12-24: "big performance patch", then "also work on the world loading faster").
Branch `claude/project-thread-pn5rah`. Agent: Claude Code. Owner: Kyle.

## What was measured first

`main` 3eb80bdb on the 4-core cloud machine (2.1 GHz, no graphics card, so no drawing), the real game booted headless and timed frame by frame with `FrameTimes`.

- A sprint (6.8 m/s) and flights at 14 and 35 m/s for 40 s each: about 17 ms a frame, 23 ms with Shift, and no long stop left (two frames over 100 ms in all) since pull requests 644 and 662.
  Nearly half of each frame is the background land builder filling the frame up to its target, as designed.
- A new world took 42 s to load, and a save 2 km from the start 86 s: that is where the time was.
  Eight 512 m regions were made behind the loading screen at about 4.4 s each, and a load made the start's eight first and then the saved place's eight.
  Of a region's 4.4 s, 2.5 s was placing its plants on the main thread: every chunk column asked all 51 species about each of 16 to 25 parent cells, about a million questions a region, nearly all answered "nothing here".
- Triangles, draws and video memory need a graphics card: not measured here (the next step, on Kyle's PC).

## What changed

- **Plants are placed about three times faster** (`GenPlacement._cell_clumps`, `_plant_table`).
  A 7 m parent cell is worked out once for every species and only the species with a clump in it are kept, so a column reads 16 to 25 short lists.
  A species' parent roll is looked at before anything else, against the most it could ever need (its density times its weight inside a colony): four in five are turned down by that one hash, with the same outcome as the full check.
  A woodland plant looks for its trees (cached) before its ground is read.
  The plants come out the same, in the same order: the generation fingerprint is unchanged and there is no save change.
- **Only the land the first view draws is made behind the loading screen** (`WorldStart.start_reach`: the view distance + 48 m).
  The rest of the land kept round a player is queued for the background builder at once, nearest first, as land ahead of a walking player is.
  The same holds for a load, an F6 jump and a longer view chosen in the options (`WorldStart.ready_regions`).
- **A world about to load a save makes its land where the save's player stands** (`SaveSystem.peek_player_pos`), and looks for no start point: the save brings each player's own.
  The file is read once (`load_game` takes what the look read).
- **The voxel item models are built on every worker thread** (`VoxelItems.prewarm`, `_boxes_surfaces`, `_grid_arrays`): the surfaces are worked out by the workers and handed to the renderer on the main thread.
  The meshes are the same, corner for corner.
- The loading bar's stage weights follow the new times (`LoadingScreen.STAGES`).

## Numbers (the same machine; its speed drifts by up to a third between runs, so the frame times while moving are unchanged within that, and no flight had a stop: at most two frames over 100 ms, the worst 128 ms)

| | before | after |
|---|---|---|
| New world, start to playing | 42 s | 22 to 25 s (two runs) |
| Loading a save 2 km from the start | 86 s | 29 s |
| Regions made behind the loading screen (new world) | 8 | 4 |
| One region made at once | 4.4 s | 2.7 s |
| A region's plants and other things placed | 2.5 s | 0.9 s |
| Voxel item models built | 3.1 s | 2.1 s |
| Sprint, average frame | 17.1 ms | 14.1 and 18.7 ms (two runs) |
| Flight at 14 m/s, average frame | 17.9 ms | 17.9 and 21.3 ms |
| Flight at 35 m/s, average frame | 23.4 ms | 20.6 and 26.4 ms |

A processor with more cores gains more from the item models and less from the region count's saving (its column workers were already fast); the plants' share is one thread on any machine.

## The F6 jump to the sea (added the same day)

Kyle, 2026-12-24: "my game is frozen again when i tp to the beach".
- The F6 "nearest sea shore" jump made the land at the shore before `_jump_far` opened its loading screen, so the window stood still with nothing on it (25 s headless here, 77 s with his save on his PC), then went on behind the screen.
- The jump now opens the loading screen first and finds the ground once the land is made (`_jump_far`'s `on_ground`).
- A region at the coast took about 2.5 s to place against 1 s inland: each sea plant species worked out its patch field at every second block of sea. A point whose roll fails even at the most the field can be is now passed over first, and the seas are listed once a column, not once a species (`GenPlacement._place_sea`). Placing a coast region went from 2.4 to 1.3 s, with the same 13,103 generated things in the two regions at his shore.
- In his world's seed from the start, the whole jump took 32 s here, all of it behind the loading screen (six regions, then the ground's meshes).
- His first freeze lasted over half an hour, which this does not explain; nothing here made it happen again.

## Far changes left for later (added the same day)

Kyle, 2026-12-24, picking question 93301: "load the land near your saved spot first, and the rest a bit at a time after".
- A load made every 512 m region a save had a changed chunk in before play started, 2 to 3 s each on the 4-core test machine.
- Now a change in a region not made yet is kept aside, as a co-op client keeps the host's (`VoxelWorld.net_late`), and written when its chunk column is filled; reading any block there fills it, so nothing reads that land without the change.
- Those regions join the background queue after the land round the players (`VoxelWorld.load_regions`); a save made meanwhile keeps the changes still waiting (`SaveSystem.snapshot`).
- A save with changes in six far places: the load took 38 s before and 23 s after (a new world takes 22 s); the six regions were made over the next 44 s of play, with one frame of 0.17 s while one far region was begun (it lays out the rivers round it in one frame, as it does when a player walks there).

## How it was tested

- `tests/smoke_loading_speed.gd` (new step `smoke_loading_speed`): each species' clumps from the all-at-once cell are the ones the species gets on its own, over 576 cells; models built on threads equal the ones built one at a time (arrays and formats); a save's place, the hand-over to the load, a missing and a damaged save; the start's reach; a sea plant's patch weight never passes the most its roll is first held against; a change left for land not made yet is saved, queued, and written in quietly when the land is made.
- The generation fingerprint (`tests/golden/generation.txt`) and `smoke_regions` pass unchanged.
- The full smoke test (4 shards), the boot test (its region check now reads `WorldStart.start_reach`) and the walk test on High and on Low with 2 threads pass.
- Not done: a load timed on a real PC, and anything on a graphics card.

## What is left

- How much land to make behind the loading screen is Block's or Kyle's to settle (question 93302).
- The models are built again at every start of the game (question 93303).
- The first frame after a start is still about 0.3 s (the first tick), hidden by the loading screen's settle frames.
- `main`'s walk test player still dies about 66 m in (noted on 2026-12-23), so its last 35 s time a paused game.
