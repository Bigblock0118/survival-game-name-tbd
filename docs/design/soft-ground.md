# Soft bog ground

How it works now (first draft on main, pull request 556; an early draft like every mechanic).
Decided by Block, 2026-12-23, question 2504 (a): bog ground slows and tires you, refuses buildings and takes a trackway of hurdles or planks; no sinking.

- `SoftGround` (`scripts/gameplay/soft_ground.gd`) reads `data/survival.json` "soft_ground": the block types that are soft (`blocks`, today `bog_moss`), `walk_mult`, `move_above_mps` and `activity`.
- **Slows:** `GameAuthority.speed_factor` multiplies in `SoftGround.walk_mult` for the block under the player's feet (0.6 in the first draft).
- **Tires:** `PlayerSurvival.move_activity` asks `SoftGround.activity` first: moving faster than `move_above_mps` over soft ground counts as `activity` (0.8, a sprint's worth), since slowed walking would otherwise read as standing still.
- **Refuses buildings:** `PlaceUses.route` asks `SoftGround.placing_blocked` and answers "The bog is too soft to build on."
  Building pieces (`Shapes`), whole blocks, dry stone and placed systems' kits are refused; loose material, fires, traps and things set down are not buildings.
- Whatever lies on the bog is what the feet are on, so ground laid over it walks firm.
- Runs on the host like every other speed and meter rule; nothing new is saved or sent.
- Not built: the trackway (pen hurdles, planks laid flat, and brushwood bundles too; Block, on cards, 2026-12-24, question 3108), whether frozen bog walks firm, animals on soft ground.
- Checks: `tests/smoke_soft_ground.gd`.
