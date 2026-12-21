# 2026-12-21: System registry for placed systems (question 1603)

Asked for by Block ("work on each of these", about the efficiency audit's remaining items); branch `claude/project-thread-pqpnbr`.

## What changed

- New `Systems` (`scripts/gameplay/systems.gd`): a placed system lists its hooks once in its own file (`system_hooks()`), and is named once in `Systems._list()`.
- The shared dispatchers ask it for the types they don't handle themselves: `Interactions` (E), `TakeUp` (hold E), `RightClick` (what is sent, what takes items), `PlaceUses` (items onto a thing, kits set down), `EntityManager.aabb_of`, `Gathering.cure_entity`, `GameAuthority.swing_seconds` and `_swing_entity` (left-click work), `TargetHints` and `RmbHints`, and `EntityViews` (building, restyling, redrawing, turning parts, prewarm).
- Moved into it: the mills, shafts and gears, powered machines and the juice press, whose lines in 12 shared files are now one registry line in each.
  A new placed system now touches two shared lines (its `_list()` entry and its smoke step row).
- `EntityViews` keeps one helper per registered view script (`system_view`), instead of a field per system; `MillViews.process` takes the same arguments as `DriveViews.process`.

## Behaviour

Unchanged: each dispatcher asks the registry where the moved lines were, and registered types are each system's own.
Kit checks and right-click hints run in the old order.

## Tests

- New step `smoke_systems` (`tests/smoke_systems.gd`): every registered type has its hooks and is out of the shared lists; the press goes through its reach box, right-click, crank pace and hold E; a mill and a shaft are drawn, restyled, redrawn and forgotten through the registry.
- `smoke_mills`: its two `MillViews.process` calls take the new argument (no check changed).
- Unchanged and passing: `smoke_mills`, `smoke_power`, `smoke_power_cache`, `smoke_juicing`, `smoke_take_up`, `smoke_storage_place`, and the target box golden `smoke_target_hints`.

## Open

Questions 1650 (which systems move next) and 1651 (one shared "something there already" check), in `docs/questions/q1650-system-registry.md`.
