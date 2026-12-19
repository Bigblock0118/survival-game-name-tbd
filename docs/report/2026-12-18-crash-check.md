# Crash check before the copper playtest (2026-12-18)

Asked for by Block after Kyle's copper playtest crashed, to look for other crash bugs while Kyle fixes the one he hit.

## What was checked

- The full smoke test on main (0d0345da): 3,825 passed, 0 failed, in all four shards.
- A headless soak of the real game (`main.tscn`): 40 jumps across the map out to 2.5 km, random views, debug time skips of 6 to 300 hours, and a quicksave and quickload every ten jumps, with every engine and script error logged.
  It logged no errors.
  The only long frames were the time skips themselves (up to 9 s for a 300-hour skip, which cures and regrows everything at once) and the first frames in a fresh far region (about 2 s).
- The worker-thread code (`VoxelWorld.prefill`, `prefill_start`, the background region job, the mesher) for anything that writes what the workers read.

## Fixed: background fills could crash the game

`Trails.seed_some` starts chunk-column fills on worker threads without waiting (`VoxelWorld.prefill_start`) and finishes them on a later frame.
The fill workers read the world's `chunks`, `columns` and `erratics` dictionaries.
In between, the main thread could add to those dictionaries: walking or looking into a new column adds its chunks (`_chunk_raw`), and a background region that finished its column data writes `columns` and `erratics` and carves caves into them (`WorldGenerator._columns_done`).
A dictionary that grows can move its storage while another thread reads it, which can crash the engine outright, at random, most likely while exploring.
Now `_chunk_raw` (only when it makes a new chunk), `set_column`, `drop_column` and `_columns_done` wait for the fills in flight first (`prefill_poll(true)`; a fill takes a few milliseconds).
The rule is added under "Worker threads" in `CLAUDE.md` and `CONVENTIONS.md`.

This is a race, so no test can make it happen on demand; the smoke test and the soak pass with the change.
