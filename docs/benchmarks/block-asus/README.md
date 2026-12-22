# F10 benchmark reports from the ASUS VivoBook

Raw F10 reports from Block's ASUS VivoBook M570DD, shared by Block on 2026-12-22 so they can be read against the hardware targets.
The report file names are the date and time each one was written (Block's local time, UTC-5).
Nothing in them was edited; they hold only the hardware and the game settings.

Machine: AMD Ryzen 5 3500U (4 cores, 8 threads, a 15 W laptop processor) with an NVIDIA GeForce GTX 1050 4 GB, Windows, `forward_plus`.
In `docs/roadmap/hardware-targets.md` it stands for the Recommended tier (a little faster than the tier's GT 1030 or RX 560).

| File | Preset | Window | Run (UTC) |
|---|---|---|---|
| `benchmark_2026-12-21T20-21-26.txt` | Medium | 1600 x 900, windowed | 2026-12-22 01:19 to 01:21 |
| `benchmark_2026-12-21T20-31-52.txt` | High | 1600 x 900, windowed | 2026-12-22 01:28 to 01:31 |

Read these with three things in mind:

- **The Godot debugger was not attached**, so the threaded figures (new land, `EntityViews`, meshing) are what a player would see.
- **Both runs are one session on one world**, Medium first, then High (the world generation line is the same in both).
  Switching to High lengthens the view from 160 to 300 m, and the High report shows land for the longer view still loading through most of its sweep (new land 12 ms a frame, chunk meshes 6 ms, `EntityViews` 5.5 ms; on Block's PC on High they are under 0.5 ms together).
  So the High figures are the cost of loading that land, not a steady High frame; see the report.
- **The build is a `main` from after PR 417** (the report has the "hidden chunks", "ground groups" and "far entities let go" parts that PRs 411, 416 and 417 added); the exact commit isn't in the report.
  The window, 1600 x 900, is about 70% of the pixels of a 1920 x 1080 screen.

See `docs/report/2026-12-22-asus-f10-review.md` for what they show.
