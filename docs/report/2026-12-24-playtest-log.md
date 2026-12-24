# Local playtest log (2026-12-24)

Asked for by Block: the game writes a local log of deaths, first held items, hints and tips, stuck points and frame spikes.
Built: `PlaytestLog` (the file), `PlaytestWatch` (spikes, stuck points, first held items, hints), a hook in `PlayerSurvival.die` and `HUD.tip`, `Main._begin_playtest_log`, the Options → Game switch, `tests/smoke_playtest_log.gd`, `docs/design/playtest-log.md`.
No save version change; no new question numbers; nothing leaves the PC.
Design: `docs/design/playtest-log.md`.
