---
name: add-placed-system
description: Add a new placed system, a thing with its own entity type that is set down in the world, used and taken up. Use when a branch adds one, or moves an older one into the system registry.
---

# Add a placed system

A placed system plugs in through the system registry instead of adding lines to the shared dispatchers.
The rule is under "Leave alone" in `CLAUDE.md` (Block, questions 1603 and 1651); the hooks are listed in `docs/design/system-registry.md`.
Its kit item, art, guide page and plan lines follow skill `add-item`.

## Steps

1. Read `docs/design/system-registry.md`, and `Mills.system_hooks()` as a full example.
   A session with the code graph connector asks it who calls the hooks it will use ("The code graph" in `CLAUDE.md`).
2. Write the system's helper in its own file under `scripts/gameplay/`, with `const TYPE := "<type>"`.
   Its logic stays there; `game_authority.gd` keeps only the `request_*` gateway and the wiring.
3. Give the helper `static func system_hooks() -> Dictionary` at the end of the file.
   Use only the hooks it needs: `aabb`, `interact`, `take_up`, `use_on`, `step`, `hint`, `mesh` per type; `place_item`, `rmb_hint`, `views` per system.
4. Add the class to `Systems._list()`, one line, in the order its kit and right-click checks should be tried.
5. Its set-down asks `PlacedThings.is_free(a, pos, radius)` for "something there already", not its own list of types.
6. Its target box and right-click line go in its own helper in `scripts/ui/target_hints/`, named as the `hint` and `rmb_hint` hooks, never in `main.gd`.
   Add a target to `_targets` in `tests/smoke_target_hints.gd`, then write the golden file again and read what changed:
   ```
   godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_target_hints --write-target-hints-golden
   git diff --stat tests/golden/target_hints.txt
   ```
7. Something a second system would need and no hook covers: add a hook to the registry, not a line to a dispatcher.

## Co-op

The full checklist is "Checklist for a new system (co-op)" in `docs/design/coop.md`.

- A new `request_*`, or a debug call the F6 panel makes, gets its entry in `ReplicaAuthority.FORWARDED` and an override in `ReplicaAuthority` if the client should show something at once.
- What changes over time is stepped from the host, from game time, never from the frame clock.
- State clients must see lives in entities, chunks, the player dict or `NetSync.shared_state()`.
- UI and player code read `main.local_pid` or a panel's `pid`, never a literal `1`.

## Checks

- Its smoke checks go in a new `tests/smoke_<name>.gd` with `static func run(t)`, which is found and run as the step `smoke_<name>`; it finds its own site with `t._find_flat_site(x, z)`.
- Run it alone, and with the registry's step:
  ```
  godot --headless --path . --import
  godot --headless --path . -s res://tests/smoke_test.gd -- --only=smoke_<name>,smoke_systems
  ```
- No free items: taking it up, breaking it or letting it fall gives back no more than went in; add a round to `tests/smoke_no_free_items.gd` for a new way of giving things back.
- Saved state changed: skill `bump-save-version`. The rest: skill `run-tests`.

## Plan files

- A new file `docs/design/<system>.md`, a line for it in `docs/design/README.md` in its sorted place, and its name under "Registered so far" in `docs/design/system-registry.md`.
- The part's file in `docs/roadmap/`, and what was built in the pull request description (no report file).
