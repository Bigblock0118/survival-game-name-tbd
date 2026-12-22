# Sluice, compost bin, threshing floor and crushing stone in the registry (question 1650)

Decided by Block, 2026-12-21, on a card: (a), these four next as one small pull request; each core placed type only when a branch next changes it.
Branch `claude/project-thread-ns40fj-registry`.

## What changed

- `Sluices`, `Pounding` (threshing floors, crushing stones and querns, one entity type) and `Compost` each have a `system_hooks()` and a line in `Systems._list()`, ahead of the mills.
- Their lines left the shared dispatchers: E (`Interactions`), hold E (`TakeUp`, its `TYPES`), right-click (`RightClick`, its `TAKES`), what a right-click does (`PlaceUses`), the reach box (`EntityManager.aabb_of`), the curing pass (`Gathering`), left-click work (`GameAuthority.swing_seconds`, `_swing_entity`), the target box (`TargetHints`), the right-click hint (`RmbHints`), the views (`EntityViews`) and the tall grass rule (`TallGrass.placing_blocked`).
- Two small hooks were added for what the four needed and the registry didn't have: `rmb_set_down` (a set-down line asked late, after the lines for placed things) and `clear_grass` (the kit needs tall grass cleared first).
- Nothing plays differently, and no save changes.

## Why the order is the same

- The sluice's right-click lines (panning too) sat just before the registry's, so it comes first in `_list()`.
- A threshing floor's load line, and E, hold E, the curing step and the reach box, are keyed on the entity's own type, which no other check takes.
- The crushing stone's and compost bin's kits and ears spread to thresh were tried earlier in `PlaceUses.route` than the registry is; `smoke_systems` now goes through every item and checks that none they take is wanted by a check now tried before them.
- The set-down lines for the stones and the floor stay where they were in `RmbHints`, through the new late hook.

## Checks

- `tests/smoke_systems.gd`: the three types are registered with their hooks and flags, steps as before (sluice and bin step, pounding doesn't), kits and the grass rule, and the order check above.
- The systems' own steps (`smoke_pounding`, `smoke_husbandry_answers`, `smoke_mining`, `smoke_m5_farming`, `smoke_voxel_pieces`) and the target box golden (`smoke_target_hints`) run unchanged in the shards.
- `smoke_target_hints` run alone fails the same 8 looks on main as here (its site has tall grass when no earlier step ran); it passes in its shard.
