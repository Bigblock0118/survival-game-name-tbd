# World start moved out of `main.gd` (2026-12-23)

Question 2202's first half, decided by Block (2026-12-22: "all three, small PRs each"), from the outside review check (`docs/report/2026-12-22-outside-review-check.md`).
Pull request 514, branch `claude/main-world-start`.

## Why

`main.gd` is one of the shared files nearly every system adds a line to.
`_start_world` was its longest function: about 150 lines that made the clock, the land, the entities, the authority, the player, eight views and seven HUD panels, and wired their signals.
A new view or panel meant another edit in the middle of it.

## What moved

A new helper, `WorldStart` (`scripts/core/world_start.gd`, 249 lines), holds what `_start_world` built, in the same order:

- `WorldStart.world(m, launch)`: the clock, the land round the start, the entities and their views, the chunk renderer, the authority (a `ReplicaAuthority` when joining), the spawn, the local player and the first meshes and models.
- `WorldStart.surroundings(m)`: sound, weather, snow, fall mist, the small views (clues, paint, sap spouts, blazes, bee nests, tall grass) and the F10 benchmark.
- `WorldStart.panels(m)`: the inventory, the F6 debug menu, the woodpile list, the map, the field guide, the craft picker, the emote wheel, what being pushed or hurt does, the player's signals, the one-life watcher and its badge.
- `WorldStart.find_spawn(world, entities)` and `SPAWN_HINT`, which only world start used.
- `WorldStart.ready_regions(world, at)`: the body of `main._ready_regions`, which stays as a one-line forward for the loads that call it.

`main._start_world` is now the list of steps: the three calls above, then co-op (`_start_net`), opening the chosen world, the graphics settings, the first tip, data errors and the mouse.
`main.gd` went from 1,205 to 1,040 lines.

Everything the helper makes is still kept in main's own variables (`main.world`, `main.player`, `main.inv_panel`...), so no other script or test changed how it reads them.

## Behaviour is unchanged, and how that was checked

- **A startup probe, before and after.** A throwaway script booted the real game and wrote down main's children in order with their pause modes (24 nodes), the HUD's children in order (12), who is connected to 63 signals and in what order, and the spawn point, view angle, kept distance, entity and chunk counts.
  The two runs differ only in the name Godot prints for the 11 lambdas that moved (`main.gd.<lambda>` became `GDScript.<lambda>`); every node, order, connection and value is the same.
- The lambdas read main's variables when they are called, as they did inside main (`m.local_pid` changes when a client joins), not copies taken at start.
- Boot test: `BOOT CHECKS: 0 failed`.
- Walk test on High: `WALK TEST: 0 failed` (worst frame 108 ms, one frame over 100 ms; the limit is six).
- Smoke test, the steps that start main or read its source (`--only=smoke_start_menu,test_coop`): 138 passed, 0 failed. The whole suite runs in CI.
- `gdlint` on the changed files: no new problems (`world_start.gd` parses and is linted; `main.gd` is one of the files gdtoolkit can't parse, as before).

## Checks changed

- The co-op step's check that `main.gd` never reads a literal player 1 (`authority.players[1]`) now reads `world_start.gd` as well, since that code moved there.
  Nothing was removed or loosened.

## What it does and doesn't fix

- A new view or panel is now a line in a 250-line file about one thing, not in `main.gd`.
- Two branches that each add a line at the same place in `WorldStart` still conflict, the way they did in `main.gd`; the move doesn't change that, it only gets them out of the way of everything else `main.gd` holds.
- Question 2203 stays as Block answered it: no size check in CI.

## Next

- The co-op wiring (`_start_net` and its callbacks, about 140 lines) moves the same way once pull request 468 has merged or closed: it adds lines in `_on_net_joined`.
