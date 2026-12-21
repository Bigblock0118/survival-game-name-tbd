# Power networks kept until a drive piece changes (2026-12-21)

The second of the efficiency audit's quick fixes (Block chose them, question 1600; audit report `docs/report/2026-12-21-efficiency-audit.md`).
Branch `claude/power-net-cache`.

- `DriveTrain.nets` kept the worked-out networks until `EntityManager.adds_removes` changed, which counts every entity added or removed anywhere.
  While new land's entities join in the background it went up 8,000 to 15,000 times in 300 to 600 frames, so the networks were worked out again about every frame they were asked for: 2 ms at 200 shafts, 22 ms at 1,000.
- `EntityManager` now keeps a change count per entity type (`type_version(types)`, raised by adds, removes, co-op updates and `bump_type`), and the networks key on the drive, mill and machine types; a belt tied or untied calls `bump_type`.
  A co-op client now also sees a belt join or part networks when the host's update arrives (before, it waited for some other entity to be added or removed).
- `FireSpread.wild_fires`, the list animals read every frame, keys on fires only in the same way.
- Same outcome: the networks and the wild fire list are the same lists, worked out less often.
- Checks: `tests/smoke_power_cache.gd` (an unrelated add or remove keeps both caches, new or removed shafts and fires are seen at once, a belt bump and a split network are seen).
