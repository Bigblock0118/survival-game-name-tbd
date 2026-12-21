# Windows export and the Low walk check in CI (2026-12-21)

Asked for by Block (questions 1616 and 1617, answered on cards 2026-12-21).
Branch `claude/project-thread-sepm5i`. Design and status are in `docs/roadmap/hardware-targets.md`, new questions 1720 to 1722.

- `export_presets.cfg`: one preset, "Windows Desktop" (x86_64, `.pck` beside the `.exe`). Exporting here on Linux with the Godot 4.8 templates takes 13 s and gives a 105 MB `.exe` and a 208 MB `.pck`.
- `.github/workflows/export-windows.yml`: exports on every pull request and push to main, checks the files (sizes, `data/*.json` and the voxel item models present, no tests, tools or docs inside) and uploads `StoneAndEmbers-windows.zip`. It is not part of the `smoke` gate.
- `tests/walk_test.gd` gained `--preset=N` and `--threads=N`; `WorkerThreads.limit_processors` holds the game's own thread counts to N. The `walk` CI job is now a two-run matrix: High, and Low with 2 threads under `taskset -c 0,1`.
- Local numbers (4-core cloud machine, Low, 2 threads on cores 0 and 1): standing 15 ms average, walking 20 ms average with a worst frame of 114 ms and 3 frames over 100 ms (limits: 300 ms and 6), standing after the walk 34 ms average. It passes.
- `smoke_lag_pass` checks that `limit_processors` is honoured and can be lifted (55 passed, 0 failed when run alone).
- Not tried: running the Windows build on Windows (question 1720); a full 4-shard smoke run (the changed files are only the thread counts, run alone above).
