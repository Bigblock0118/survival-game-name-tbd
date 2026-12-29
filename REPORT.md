# Build report: Stone Age (M3 to M6, with M8 started)

This file started as the Milestone 3 report (survival meters) and grew an "Also in this build" section for each system added until 2026-12-18; that body is now in the archive (see "Where the details are" below). Since 2026-12-18 (asked for by Block), new reports are separate files in `docs/report/` instead, so parallel pull requests don't conflict here. Where things stand overall, milestone by milestone, is in the status table in `ROADMAP.md`: M4 and M4.1 are built, M5 (building) and M6 (playtest and co-op) are in progress, and M8's copper bridge has started with pottery, panning and the charcoal clamp.

**Engine:** Godot 4.8 stable, GDScript only. Older reports are in `docs/` (M2 is `docs/REPORT_M2.md`).
**Tests:** CI runs the smoke test, the walk test and the lint on every pull request; the counts change too fast to keep here.

**Repository review fixes (2026-12-18, asked for by Block):** game trails no longer freeze the game when you reach new ground (1.3 s at the start of a new game, 0.4 s per 64 m of new ground) or mark untouched chunks as yours (a new game's first save was 133 KB of trail chunks; now none); the 5-second curing pass is spread over frames instead of a 20 ms stutter; saves are swapped in whole, so a crash while saving can't break the last save; cold, empty fire pits are no longer stepped; co-op animal updates stay under the packet limit. Checks in `tests/smoke_review_fixes.gd`. The full review is in the PR.

**Saves:** the current save version, and what each version from 20 to 85 changed: the number is `SaveSystem.VERSION` in `scripts/save/save_system.gd` and the history is in `docs/design/save-versions.md`, with later bumps explained in their reports under `docs/report/` or their pull request descriptions (this line used to name the number and fell behind, so it no longer does; 2026-12-22). Earlier versions: (version 19, co-op: players who left are kept aside; version 18, trails; version 17, the off-hand slot and maps; version 16, wear slots; version 15, plant growth stages; version 14, storage: the M4 food stores became grid storage entities; version 13, M4.1 coppice shifts generated entity ids; version 12, world details: springs, fords and marsh plants change the generated entity ids; version 11, moving water, saves pending water flow, floating items' step and breath; version 10, block storage rework, saves chunk palettes as block names; version 9, world generation phase 1, saves generated entities as changes only; version 5 added each player's meters; version 6, M3.1, added workpiece flaws, outline placement and stages, and each player's crafting skills; version 7, M4 fire, adds fires; version 8, M4 firewood, adds woodpiles, and wood now seasons only in them). Older saves are refused; start a new game.


## Where the details are

- The Milestone 3 survival report (decisions, what the player sees, how each meter works, night 1 as tuned, co-op readiness, controls, files, known limits) and every "Also in this build" section written up to 2026-12-18 are in [`docs/report/archive/2026-12-m3-to-m6-build-report.md`](docs/report/archive/2026-12-m3-to-m6-build-report.md).
- How each system works now is in `docs/design/` (index: [`docs/design/README.md`](docs/design/README.md)); this report only says what was built when.
- Reports written since 2026-12-18 are one file each in `docs/report/`, named `<yyyy-mm-dd>-<topic>.md`; the newest are at the end of a sorted listing.
- Older milestone reports are in `docs/` (`REPORT_M0_2.md`, `REPORT_M1_2.md`, `REPORT_M2.md`).
