# Land loads faster (2026-12-28)

Asked for by Kyle (2026-12-28: "can we work on making chunk of land load faster?").
The loading pass of 2026-12-24 (pull request 725) made a world's start and a load quicker; this one is about land coming in round a moving player, after a jump, and after a longer view is chosen.

## How it was measured

The real game run headless on a 4-core cloud machine with no graphics card, held to 60 frames a second, on High (300 m view): stand until the view is in, fly 40 s at 14 m/s (the F6 flight's speed), then stand until nothing is left to load.
Each frame the run notes how far off the nearest land not drawn yet is, and at the end of each part how much was filled and meshed.
Temporary counters in the fill, the mesher's queue and the worker tasks said where the time went; none of them is in the branch.

## What was slow

- Filling a chunk column with blocks took about 58 ms of a worker's time.
  The world's lowest 64 blocks and more are granite under the beds, and each of those blocks was a call to `Geology.rock`.
- The mesh workers stood idle most of the time: about one thread in four did all the meshing.
  Chunk meshes were low priority tasks, and Godot's worker pool runs those on under a third of its threads (`threading/worker_pool/low_priority_thread_ratio`, 0.3), which is one thread on a 4-thread machine, two on 8 and four on 16.
- A frame sent chunks to the workers and then uploaded finished ones, so a finished chunk kept its place among those in flight until the frame after next: half the places went unused.
- A batch of columns to fill was gathered from the first 48 chunks in the queue, which is about six columns, and no other batch started until it was in.
- With a region still being made ahead, 48 chunks waiting on it ended the look through the queue, and the land beside it that could be meshed waited too.
- When a player moves, every chunk comes in at the view's edge, where its ground group can't join yet, so its arrays are let go and it is meshed a second time when the group joins; those second meshes were queued ahead of new land (27 % of the meshing in the flight).
- Each filled column cost the main thread about 0.9 ms: 0.5 ms of it making the trails' index of worn columns again (it was made again whenever a new trail column had appeared), 0.2 ms resetting 24 chunks' palettes to what they already were.

## What changed

- `WorldGenerator.fill_column` writes each cell's plain granite in a run and the chunks wholly under every cell's granite with one fill (`_granite_top`, the same test `Geology.rock` makes, so they can't differ by a rounding).
  A column's fill takes about 6 ms on a worker; the blocks are the same (the generation fingerprint is unchanged, no save version change).
- `ChunkRenderer` meshes by lanes (`_send`, `_lane`): at most `WorkerThreads.land_count()` worker tasks (half the machine's threads), at high priority, each meshing queued snapshots until none is left, with two chunks sent ahead for each lane.
- `_upload` runs before `_dispatch`.
- Fill batches are four columns for each fill thread (at least 12), gathered column by column, also while every lane is busy; their columns are finished a few a frame (`VoxelWorld.prefill_poll_some`), from the shared frame budget.
- Columns waiting on a region are passed over (up to 256 a frame) instead of ending the look.
- Chunks meshed again for their ground group queue behind land not drawn yet; a drawn chunk that changed (an edit) goes to the front.
- `Trails.put` and `drop` keep `restamp`'s index in step; a chunk made for a fill keeps its palette (`ChunkData.has_palette`).

## Measured (4-core cloud machine, High, single runs; the machine's speed drifts by a tenth or more between runs)

| | `main` f9a6631a0 | this branch |
|---|---|---|
| A longer view chosen (Low to High at the start): its 7,021 chunks in after | 49 s | 19 s |
| Flight at 14 m/s: nearest land not drawn yet, middle of the flight | 181 m | 290 m |
| Same, the worst tenth of the flight | 149 m | 239 m |
| Chunks still waiting when the flight ends | 9,798 | 2,091 |
| And all in, standing still, after | 37 s | 9 s |
| Frames in the flight: middle / 99th percentile | 28 / 70 ms | 32 / 79 ms |
| Low on 2 threads, sprint at 6.8 m/s: frames, middle / 99th percentile | 19 / 75 ms | 17 / 44 ms |

On Low the land kept up with a sprint before and after.
The flight's frames are a little longer because more land arrives each second (its entities, tree tiles and meshes all cost the main thread time), on a machine whose main thread is over the frame target on High before any of this; a first try that gave the mesher and the fills every thread made them a third longer, which is why both now take half.

## Not measured, and what is left

- Nothing here draws: the graphics card's side (uploading more meshes a frame) needs a run on a real card, Kyle's PC.
- Flying far, land still waits on its region: making a region (its column data on the workers, its plants and entities on the main thread) is now what holds the view's edge back.
- A chunk that comes in at the view's edge is still meshed twice (95 KB of arrays a chunk is too much to keep for every far chunk); it now happens after new land, not before it.
