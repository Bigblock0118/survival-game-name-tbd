# World generator crash hunt (2026-12-24)

Asked for by Block's coordinator after smoke shard 1 of pull request 856 crashed on Block's PC.

## What was seen

Smoke shard 1 crashed with signal 11 on Block's PC (20 threads, 8 column workers), 0.8 s into `-- world generation`, while the first region of the test world was being made at once (`VoxelWorld.generate` → `WorldGenerator.run` → `build_region`).
The same commit passed shard 1 on GitHub's runner.
The GDScript backtrace names `WorldGenerator._column_data`, at the line that sorts the nearby ponds (`for p in near_ponds: if centre.distance_to(...)`), on a worker thread.
The "The caller thread can't call `propagate_notification()`" error printed just before it is a symptom, not the cause: Godot's crash handler sends its crash notification to the scene tree from the crashing thread, which here was a worker.
The official build has no symbols, so the C++ backtrace stops at libc.

## What it was not

The salt spring lead (the main thread adding to `_net_salt` while workers read it through `SaltSprings.cached_near`) doesn't fit this crash.
The worker died before it reached `cached_near`, and while a region is made at once the main thread only waits for its workers: every table they read was filled in `_begin` first, and nothing wrote to any of them during the crash.
Nothing else running at that moment writes what `_column_data` reads (its only shared writes are its own slot of `_columns`).

A stress run in the cloud found no crash either: the first region's column workers run 60 times over on 16 threads (about 69,000 column runs), and 400,000 sets of the per-worker noises (`_noises()`, `Geology.noises`) made on 16 threads.
So the cause of this one crash is not confirmed.
It may lie in the engine or the machine, and it is rare: no other signal 11 was found in 165 failed CI logs from 2026-12-21 to 2026-12-24.

## What was fixed

Reading the code for the lead turned up the same pattern where it can happen: while a region is made in the background (`start_region`), the game goes on, and a main-thread lookup of land further off (the F6 panel's "To the nearest floodplain", or any new caller) could lay out that land's water network and add keys to the tables the column workers are reading.
`.claude/rules/frame-time.md` names this as a crash.
Every network cache (`_streams_of`, `_fords_of`, `_ponds_of`, `_chans_of`, `_outcrops_of`, `SaltSprings.of_region` and its ring pick) now calls `WorldGenerator._net_hold()` on a miss before it adds its key: if a background region's workers are out, it waits for them, and `step_job` hands their data over as before.
Ordinary play never waits, since a region's own neighbourhood is laid out before its workers start.
A new check in `smoke_region_jobs` starts a background region, looks up far land while its workers are out, and checks that the lookup waited for them and that the region still finishes the same as when made at once.

## If it happens again

Keep the whole job log, and on Block's PC the core file if the system kept one, and note what else the PC was running.
