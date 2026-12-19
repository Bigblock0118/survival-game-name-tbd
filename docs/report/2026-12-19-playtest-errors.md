# Two errors from Block's playtest (2026-12-19)

Block's debugger showed two errors while playing (thread "Act on the code review recommendations").

## What was wrong

- `FireSpread.wild_fires` (added by PR 256) read its cached list with `get_meta("wild_fires", null)`.
  A `null` default counts as no default in Godot, so the first call each session (and after a load) printed "The object does not have any 'meta' values with the key 'wild_fires'".
  The game carried on with an empty value, so nothing broke, but animals stepping each frame raised it from `Animals.step`.
- `Player._place` played the place sound at `res["position"]`.
  Many right-click uses (putting something in storage, treating fur, smoking bees, tinting, mixing paint and more) answer without a position, so those raised "Invalid access to property or key 'position'" and stopped `_place` before its motion and the `acted` signal.
  The beam-run path already checked for it.

## Fixes

- `wild_fires` asks `has_meta` first.
- `Player.place_sound_at(res, target, fallback)` picks the result's position, else the aimed-at target's, else the player's; both place paths use it.

## Tests that catch them now

- The smoke test's `ScriptErrors` logger also counts engine errors raised by a call from game code under `scripts/` (found by the GDScript backtrace that comes with the error).
  Without the `wild_fires` fix, step `smoke_review_two` fails on it.
  The only other hit in the whole suite was the deliberate full-palette refusal in `test_block_storage`, which now takes and checks its expected error.
- The boot test adds the same logger (fails on any such error while playing) and a new check, `_test_store_by_right_click`: it right-clicks food into a basket through `Player._place`.
  Without the player fix it fails with Block's exact error.
- Smoke 1,605 + 130 + 1,130 + 1,057 = 3,922 passed, 0 failed; boot test 0 failed.
