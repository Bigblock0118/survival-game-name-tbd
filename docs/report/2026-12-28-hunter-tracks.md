# Hunter class track reading (question 3553 (c))

Block answered question 3553 with (c): the hunter class reads tracks better than other players.
Branch: `gemini/hunter-tracks` (pull request 1039).

## What the player sees

- Non-hunters see the exact same tracks, vague age words, lifetimes and 32 m view distance as before.
- Hunters read prints for 1.5× as long (54 h snow, 36 h mud, 15 h sand), spot them out to 48 m, read exact hour ages (`under an hour old`, `1 hour old`, `N hours old`), and see estimated counts (`(N animals)` or `(N people)`).

## How it works

- Added `hunter_life_mult` (1.5), `hunter_view_m` (48), `hunter_group_m` (4) and `hunter_group_h` (1.0) under `footprints` in `data/animals.json`, validated in `Footprints.validate`.
- Added optional 9th element `Footprints.COUNT` on print entries when the count exceeds 1; old 8-element prints default to 1, and `SaveSystem.VERSION` is unchanged.
- `Animals.add_wild` passes `group_size` into `Footprints.arrival`, and `Animals._move` passes `actor_id` through `Trails.step` so distinct animals stepping across the same column within `hunter_group_h` and a similar heading merge via non-saved `footprint_actors` meta.
- `Footprints.trail_count` scans `±hunter_group_m` columns for matching same-way prints within `±hunter_group_h` and 2.5 m vertically, bucketing them into 1-block lanes perpendicular to the heading so single-file trails count as 1 and abreast trails sum.
- `Footprints.reading(a, b, pid)` and `FootprintViews` (passed `m.local_pid` from `WorldStart`) check the viewer's class by `pid` (`Classes.of(a.players[pid])`).
- `Footprints.fade` and `_rain_cell` now use `Footprints.max_life_h()` so prints stay until no hunter can still read them.
- `data/classes.json` was not modified.

## How it was tested

- Updated fade timing checks in `tests/smoke_footprints.gd` and `tests/smoke_old_tracks.gd` to advance past `Footprints.max_life_h()`.
- Added `tests/smoke_hunter_tracks.gd` (auto-discovered via `static func run(t)`), using non-1 PIDs `941` (hunter) and `942` (wanderer) and restoring world state afterward.
- Godot 4.8 `--import` and `--only=smoke_hunter_tracks,smoke_footprints,smoke_old_tracks,smoke_classes,smoke_gen_fingerprint`: `191 passed, 0 failed`.

## What is left

- Open playtest tuning and design questions are recorded in `docs/questions/q103900-hunter-tracks.md`.
