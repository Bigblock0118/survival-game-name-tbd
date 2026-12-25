---
name: f10-benchmark
description: Get real graphics card frame times or screenshots by running the game's F10 benchmark on Block's PC through Remote Control. Use when a performance or rendering change needs measuring on real hardware instead of the software renderer.
---

# F10 benchmark on Block's PC

The full steps, with the paths on that PC, are in `docs/benchmarks/block/README.md`.
Read it before starting; this is the outline and what goes wrong.

- A cloud thread has only lavapipe, a software renderer: its frame times say nothing about a graphics card.
- The thread must run on Block's PC through Remote Control, and Block must be at the keyboard to approve access to the game window.
  Ask before starting, and before rendering screenshots.

1. Work in the clean clone kept for these runs, never in Block's own working copy.
   Bring it to the branch to test with no local changes.
2. Import once after cloning or pulling new art: `--headless --path . --import`.
3. Copy the game's `settings.cfg` somewhere outside the clone.
4. Start the game without the debugger and start a new world; never load or change Block's worlds.
5. Press F10.
   It waits for loading by itself (2 minutes at most), runs about three minutes and writes `benchmark_<date>T<time>.txt` in the game's user folder: wait for the file.
6. For another preset press F2 (it goes High, Low, Medium), then F10 again.
7. Close the game the thread started, and put the settings copy back.
8. Copy the reports into `docs/benchmarks/block/` on a docs branch and add a row to the report's table.
   The reports hold only hardware and game settings; check that nothing else (a user name, a path) goes in.

Runs that need no keys: `tools/bench/sun_bench.gd` (wait for "SUN BENCH DONE").

Reading the numbers: Block's PC is above every hardware tier, so it compares builds; a tier is judged against `docs/roadmap/hardware-targets.md`, and the Optimum tier by Kyle's runs in `docs/benchmarks/kyle/` too.
