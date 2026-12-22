# F10 benchmark reports from the GMKtec M8

Raw F10 reports from the GMKtec M8 (Block's daughter's computer), shared by Block on 2026-12-22 so they can be read against the hardware targets.
The report file names are the date and time each one was written (Block's local time, UTC-5).
Nothing in them was edited; they hold only the hardware and the game settings.

Machine: AMD Ryzen 5 PRO 6650H (6 cores, 12 threads) with Radeon 660M integrated graphics, 16 GB shared with the graphics, Windows, `forward_plus`.
In `docs/roadmap/hardware-targets.md` it stands between the Minimum and Recommended tiers.

| File | Preset | Window | Run (UTC) |
|---|---|---|---|
| `benchmark_2026-12-21T19-26-21.txt` | Medium | 1063 x 598, windowed | 2026-12-22 00:24 to 00:26 |
| `benchmark_2026-12-21T19-39-06.txt` | High | 1559 x 877, windowed | 2026-12-22 00:36 to 00:39 |

Read these with three things in mind:

- **The Godot debugger was attached** (both runs were started from the editor).
  It serializes worker threads, so the game ran with one worker: the `_process` parts that use threads (new land, `EntityViews`) and the meshing figures are worse than a player would see.
  The graphics card's time (the `GPU` column) is not affected by the debugger, so the GPU figures can be trusted.
- **The build is a `main` from after PR 417** (the report has the "hidden chunks", "ground groups" and "far entities let go" parts that PRs 411, 416 and 417 added); the exact commit isn't in the report.
- **The window was small**, not full screen: the Medium run drew about 0.64 million pixels and the High run about 1.37 million, against about 2.07 million on a 1920 x 1080 screen.

See `docs/report/2026-12-22-m8-f10-review.md` for what they show.
