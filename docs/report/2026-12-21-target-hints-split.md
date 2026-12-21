# Target box split into hint helpers (2026-12-21)

Asked for by Block (bug-check ranking, item 5, 2026-12-21): `main.gd`'s `_target_info` was about 370 lines and every new system added to it, so parallel branches collided.
No behaviour change: same strings, same order.

## What changed

- `_target_info`, `_rmb_action`, `_light_hint`, `_liquid_paint_hint`, `_strip_action`, `_likely_craft` and `_step_text` left `main.gd` (about 590 lines fewer) for `scripts/ui/target_hints/`: `TargetHints`, `RmbHints`, `HintCtx`, `HintBox` and one helper per system (see `docs/design/target-hints.md`).
- `main.gd` keeps a `HintCtx` and five lines that point it at the current look and call `TargetHints.info`; its `_tool_q` and `_likely_cache` moved into `HintCtx`.
- The right-click checks keep their old order; each helper's `rmb...` answers or passes to the next (`null`).

## Test

- New smoke step `smoke_target_hints` (`tests/smoke_target_hints.gd`, golden file `tests/golden/target_hints.txt`): 1,748 looks, each compared with what the old code said.
- The golden file was made by running the old `main.gd` functions over the same looks before any of the new code was wired in; the new code gave the same answer for all of them, and a changed string makes the step fail.
- The step puts the entity id counter back as it found it, so later steps see the same ids.
