# Survival crafting game: rules for Claude Code sessions

A hardcore, realism-focused survival crafting game: Stone Age → copper/bronze/iron → industrial.
Read `REPORT.md` first: it describes the current milestone, what changed and what is still open. Then read `ROADMAP.md`: it has the full plan, with every milestone, feature and open decision discussed so far.

## Deciding what to do next: follow ROADMAP.md

`ROADMAP.md` is the agreed plan for this game. Base every decision about what to build, and how a feature should work, on it. Don't work from a general idea of what a survival game needs.

- **Choose work from the roadmap.** Take the next milestone in its status table, or an item the person you're working with names. Anything the roadmap doesn't list is new scope: propose it before building it.
- **Settled decisions stay settled.** The milestones marked done, the rules under "Design rules already decided" below and the decisions recorded in the roadmap are fixed. Don't reopen or quietly change them. If one seems wrong, say so and ask.
- **Open questions stay open until someone answers them.** Don't pick an answer for a question listed under "Open questions" in the roadmap. Ask the person you're working with, and offer options with a recommendation. A choice that the roadmap doesn't cover is handled the same way: ask, don't guess.
- **Change the plan only in the open.** Record an answered question, a new decision, a new feature, or a milestone added, moved or split in `ROADMAP.md` in the same pull request. That way both developers see it and review it. Update the roadmap's status table when a milestone ends.
- **If they disagree,** `ROADMAP.md` and this file say what is intended. When the code or `REPORT.md` doesn't match them, point out the mismatch instead of silently picking one.

## Engine and code

- **Godot 4.8 stable only.** No other version, and no beta builds.
- **Pure GDScript.** No engine modules, GDExtensions, C# or plugins. The voxel world is our own sparse implementation.
- **Declare explicit types where `:=` can't infer them.** Several parse errors came from this. These are the patterns that have broken:
  - A ternary such as `var a: Array[String] = [...] if c else [...]` yields an untyped Array. Assign first, then reassign in an `if`.
  - Values read from a `Dictionary` or an untyped `Array` are Variant. Write `var x: int = d["k"]` or use `int(...)`, not `var x := d["k"]`.
  - `Variant` slots (inventory stacks can be `null`) need `var st = ...` or an explicit `Variant`, never `:=` from a function that returns Variant.
- **Don't name a static function after a built-in `Script` or `Object` method.** For example, `ToolDefs.is_tool()` resolves to `Script.is_tool()` and fails with "Expected 0 arguments". That's why it is `is_tool_item()`. The same goes for `Object` virtuals such as `_get`, `_set` and `_init`: a static `_get(a, b, c)` fails to parse ("signature doesn't match the parent").
- **Static vars on `class_name` scripts can be re-initialised** when another script first touches them. Shared tables live in `Engine` metadata behind accessor functions (see `GameData`).
- **Worker threads** (WorkerThreadPool mesher and generator): call only static functions and touch only locals and packed arrays. Method calls on script objects, or reading another object's properties, from several threads were measured 8–17× slower.
- The Godot debugger (editor F5) serialises worker threads. `WorkerThreads.count()` drops to 1 when it's attached. Take real thread numbers via `run_without_debugger.bat`.
- **Game data lives in `data/*.json`** (materials, curing, items, quality, carrying, durability, test kit, recipes) and is validated at startup by `GameData`. Tune numbers there, not in code.

## Architecture (co-op ready; solo first)

- **All world and inventory changes go through `GameAuthority.request_*`.** UI and player code never edit the world or the inventory directly.
- The tool used is the one in the selected hotbar slot, read by the authority. A client never claims it.
- State is per player and keyed by ID. Entity IDs are stable, timing uses game time only, and the save file is the authoritative state.
- When the save format changes, bump `SaveSystem.VERSION`.

## Design rules already decided

- 1 m blocks split into 2×2×2 cells of 0.5 m.
- A placed cell is always the harvested form (loose dirt, rubble, cut sod), never the parent block, unless crafting makes a full block.
- Digging takes two steps: loosen or break the material in place, then collect it by hand (hold E) or with a spade. Loose material slumps.
- Digging cell by cell takes the same time as, or slightly longer than, a whole-block cut with an equal-quality tool (currently 1.05–1.13×).
- Trees are felled by technique: cut a notch on the side it should fall toward, then a back cut from the opposite side.
- Inventory:
  - A 6-slot hotbar plus a container worn on the back.
  - Full blocks stack to 16, partial blocks (cells) to 64, tools to 1.
  - Container size is the main carrying limit. Weight only slows you down.
- Quality:
  - Weighted mean of the parts, capped at the weakest part + 20.
  - Process modifiers are clamped to 0.6–1.1.
  - Stage ceilings: 40 / 70 / 100.
- Tools wear with use. Durability scales with quality.
- Crafting (M2) is **pattern-based for now**: lay stock on a surface as a workpiece, choose a recipe, knap or carve grid cells off the edge to match the outline. The user intends to move to action-based crafting once core systems are fleshed out. Assembly jobs are timed steps (hold LMB on the workpiece). Recipes live in `data/recipes.json`.
- A new game starts with **nothing**; the old tool kit is on the F6 debug panel.
- Survival (M3): meters live per player in the authority and step in fixed game-minute steps; numbers live in `data/survival.json`. Fire and shelter warm players through `GameAuthority.warmth_sources`. Water wets you in proportion to its depth where you stand (soaked at chest height). Death drops everything carried where you died and respawns you at the spawn point. Food comes from F6 until foraging is placed.
- Drying and retting take **game time** (green wood seasons in 48 game hours anywhere; fibre rets in 24 hours only while lying on the ground). Green or fresh stock works at lower quality. Crafted items keep the quality they were made with.

## Workflow

Two people work on this repository, each possibly with their own Claude session.

- **The smoke test is the gate.** `godot --headless --path . -s res://tests/smoke_test.gd` must exit 0, and end with "0 failed", before anything is merged.
  - `.github/workflows/smoke-test.yml` runs it on Godot 4.8 for every pull request, whoever wrote the change.
  - Never merge a red check. Never weaken or delete a check to make it pass unless the design change behind it was agreed.
- **Run it locally before committing** (and the boot test for UI or input changes):
  ```
  godot --headless --path . --import                    # after adding a class_name
  godot --headless --path . -s res://tests/smoke_test.gd  # exit 0, "0 failed"
  godot --headless --path . -s res://tests/boot_test.gd   # prints "BOOT TEST DONE"
  ```
  New behaviour gets new smoke-test checks in the same branch.
- **Pull before starting** (`git pull` on `main`), then branch from it.
- **One system per branch.** For example: inventory UI on one branch, survival meters on another. Don't mix unrelated systems. Shared files such as `game_authority.gd`, `main.gd` and `data/items.json` change in small, focused edits so parallel branches merge cleanly.
- **Merge only through pull requests**, reviewed by the other person (or their Claude) before merging. The PR description says what changed, why, and how it was tested. Don't push to `main` directly.
- **Work in milestones.** At the end of each one:
  - update `REPORT.md` and the status in `ROADMAP.md`;
  - stop for review.
  - If the user asks for a zip, build it in `dist/`, which is git-ignored (exclude `.godot/` and `dist/`).
- **Don't expand scope unasked.** Raise open design decisions with the user instead of picking for them.
- Ask before rendering screenshots; prefer headless checks.
- Minimum spec target is an RTX 2060 with 16 GB RAM; keep performance in mind.
