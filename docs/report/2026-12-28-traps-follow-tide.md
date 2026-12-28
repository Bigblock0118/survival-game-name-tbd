# Sea fish traps, gorge lines, and shore fill/drink follow the tide (2026-12-28)

Follow-up to Block's answer (a) to question 2457 (`docs/questions/q2450-ocean-and-coasts.md`): filling, drinking, traps and floating items follow the tide.
Floating items were left untouched (pull request 1032 handles tide-bared floating items).
First draft on main (pull request 1065).

## Findings on filling and drinking

Client-side aiming (`scripts/player/player.gd`, `VoxelRaycast.cast` with `tide = true`) already skipped sea cells drained by the falling tide, so players aimed at the bed rather than water.
However, authority-side `WaterContainers.fill` (`scripts/gameplay/water_containers.gd`) and `PlayerSurvival.drink` (`scripts/gameplay/player_survival.gd`) only checked `VoxelDefs.WATER`, not `Sea.water_left`.
Both now check `Sea.water_left(a.world, mc.x, mc.y, mc.z)` and refuse tide-bared sea cells with `"The tide has gone out there."`.

## Changes

- `scripts/gameplay/water_containers.gd`: `WaterContainers.fill` refuses sea cells drained by the tide.
- `scripts/gameplay/player_survival.gd`: `PlayerSurvival.drink` refuses sea cells drained by the tide.
- `scripts/gameplay/traps.gd`: added `Traps.stranded(a, e, hour := NAN)` for water traps (`in_water`) in sea water (`Sea.at`).
  - Checks whether the bed water cell has water left: uses `Sea.tide_m(hour)` when rolling past game hours in `Traps.step` under a live climate, or `Sea.water_left` when checking now (`AnimalHints.trap`, `WalkIns.trap_odds`, or tests in a fixed climate).
  - No per-trap tick; checked only when rolling catches or inspecting the trap.
  - Deep sea traps and freshwater traps are unchanged.
- `scripts/gameplay/walk_ins.gd`: `WalkIns.trap_odds` returns `0.0` while a trap is stranded.
- `scripts/ui/target_hints/animal_hints.gd`: `AnimalHints.trap` shows a stranded low-tide line in `b.info` when `Traps.stranded(c.authority, e)` is true.
- `docs/questions/q2450-ocean-and-coasts.md`: question 2457 updated to first draft on main (pull request 1065).
- `docs/questions/q4950-coast-survival.md`: question 4953 stale "Not built yet" updated to cite pull request 937 (`TideWatch`) and pull request 627 (shoals).
- `docs/design/sea.md` and `docs/design/animals-hunting-traps.md`: updated for traps and authority-side fill/drink following the tide.
- No save version bump and no new art.

## Checks

- `tests/smoke_traps_tide.gd` (auto-discovered by `tests/step_finder.gd`): verifies authority-side fill/drink at high and low tide, sea basket fish trap and gorge line stranding/resuming across both fixed `tide_m` and live-clock tide hours, deep-sea and freshwater traps, `WalkIns.trap_odds`, and the `AnimalHints.trap` stranded target hint.
- Godot 4.8 headless smoke test (`smoke_traps_tide,test_m41_traps,test_m4_water_containers,smoke_sea,smoke_sea_life,smoke_tidal_weir,smoke_floating_tide,smoke_tide_pools,smoke_chum,smoke_gen_fingerprint`): **285 passed, 0 failed**.
