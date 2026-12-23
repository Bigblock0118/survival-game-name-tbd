# F10 benchmark report from a co-op world, Block hosting

A raw F10 report Block took on 2026-12-22 in a co-op world with Kyle, shared so it can be read against the hardware targets and against Block's solo runs.
The file name is the date and time the report was written (Block's local time, UTC-5).
Nothing in it was edited; it holds only the hardware and the game settings.

Machine: Core i7-12700F (20 threads), RTX 4070, Windows, `forward_plus`, borderless window at 2548 x 1067 (the game's own measure of Block's 3440 x 1440 screen); the same PC as `docs/benchmarks/block/`.

| File | Preset | Window | Run (UTC) |
|---|---|---|---|
| `benchmark_2026-12-22T01-48-30.txt` | High | 2548 x 1067, borderless | 2026-12-22 06:45 to 06:48 |

Read it with these in mind:

- **Block was the host.** The report doesn't say so (F10 records nothing about co-op; question 2090), but the game tick stepped animals, spawned them and checked regions, which only the host does (a client's `ReplicaAuthority.tick` does none of it).
  Whether Kyle was still connected during the sweep isn't recorded either; the host's co-op work described in the report runs whether or not anyone is connected.
- **It is an exported build** (the report says it wasn't run from a git clone), so the commit isn't known.
  It has the five slowest frames, the animals line in parts and the "Shadow cost" line, so it is a `main` from after PR 440 (merged 2026-12-22 04:00 UTC); question 2092 asks whether exported builds should name their commit.
- **The world had covered a lot of land:** 46 regions built in the session (15 in Block's solo run of 2026-12-21, 16 in Kyle's) and 44,182 chunks in memory (17,432 solo).
- **It was night** (01:02 to 02:35 game time, sun about 40 degrees below the horizon), so the moon cast the shadows.
- **The Godot debugger was not attached**, so the threaded figures are what a player would see.

See `docs/report/2026-12-22-coop-host-f10-review.md` for what it shows.
