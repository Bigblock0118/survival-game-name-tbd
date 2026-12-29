# The big water mill: overshot wheel and powered winch (current design)

Part of "Current design" in `CLAUDE.md`.
This is how the game works right now: an early draft that may change.
When a branch changes this system, it updates this file in the same pull request.

Automation step 3, slice 2 ([automation](../roadmap/automation.md)): Block's bronze landmark (2026-12-28: "a dam feeds a large wheel that runs your saw, winch and grindstone"), question 1474 (b) (an overshot wheel fed from a dam) and question 101914 (the powered winch).
First draft on main (pull request 1310; the switchable house side, pull request 1320).

## The overshot wheel

- `overshot_wheel` is a mill (`Mills.TYPE`) of kind `overshot`; `OvershotWheels` (`scripts/gameplay/overshot_wheels.gd`) is its helper, and `Mills` forwards to it for its plan, set-down, power, box and target lines.
- Its recipe takes bronze: only a bronze ingot starts it (`metals`), so it comes with the bronze age (question 101906).
- **Where it stands:** on the ground below a dam's spill, exactly `reach_blocks` (3) blocks out in line with it, so the flume it goes up with always fits (question 131001).
  The dam's pool must stand 4.65 m over the wheel's foot (`hub_m` + `radius_m` + `flume_m` + `over_m`); the wheel needs room to turn five blocks along the way to the dam, the flume its run to the spill, and the wheelhouse level ground `house_blocks` (3) blocks out.
  The wheelhouse stands on the wheel's right as you face the dam, or on its left: C with the first piece in hand switches it while the outline follows the aim (Block on question #1311, 2026-12-29: "It should be switchable"; `BuildFlip`).
  The left-hand one goes up from the same parts mirrored across the wheel (layout `overshot_wheel|L`, `BuildParts.FLIPPED`), and the finished wheel keeps `mirror`.
  Each refusal says why in the crosshair box and on the red outline.
- **Its entity:** `pos` is the wheelhouse's far end, where the drive shaft leaves (the drive's cell); `at` is the wheel's foot, `hub` its centre, `col` the spill column it takes water from, `f` the step toward the dam, `out` the step toward the house, `flume` and `legs` the flume's run, `yaw` its turn.
- **Power:** while the dam spills, its pool's stream (`q`, through the seasons as `WaterPower.flow_mult`) times `share` falls the wheel's own height (4 m) into its buckets at `overshot_eff`.
  It has no millstones: its power goes into a bronze or stronger [drive](drive-tiers.md) through the wheelhouse's far wall (`OvershotWheels.ports`).
  It stands still when the pool stops spilling.
- **Drawn:** `OvershotViews` inside `MillViews`, parts from `tools/items/water_mill_art.py` (`assets/models/mill_models_overshot.json`): the house part (pit, last flume length, wheelhouse and gearing), the wheel turned by `SpinParts` (slower than a small wheel at the same power), and a flume length on its trestle for each block further to the dam, ending at the spill gate.

## The powered winch

- `powered_winch` is a powered machine (`Machines` kind `winch`); `Winches` (`scripts/gameplay/winches.gd`) is its helper.
- It is set down beside a hoist's pulley at the top (within `reach_m` across, the pulley at most `above_m` over its feet) and joined to a bronze or stronger drive like any machine.
- E throws its lever at the top; a pull on the hoist's rope at the bottom tugs its cord instead of hauling.
  The hook goes the other way: wound up on the drive's power (`min_w` to `max_w`, at most `up_mps`, up to `lift_kg` with the hook counted, `eff` of the power reaching the rope) or let down on its brake at `down_mps`.
  It asks nothing of the drive while it holds the hook; a load past `lift_kg` is refused.
  Hold E takes it up whole.

## Put up piece by piece

- Both go up where they will stand, as other machines do (`docs/design/building-big-things.md`; Block chose on a card that the water mill waits for this, 2026-12-28).
  Their parts and marks are in `data/hand_moves/water_mill.json`.
- The wheel's outline stands at its own foot, not at the house's far end: `OvershotWheels.plan_item` returns `site`, which `BuildSites.spot` uses in place of the entity's `pos`.
  It goes up as bronze bands on trestles, the great axle and the lay shaft, the rims, sole and spokes, the flume on its trestles, then the wheelhouse with its gearing.
- The winch goes up as its drum on trestles, the two A-frames, the lever and pull cord, then the belt pulley.

## Numbers

In `data/survival.json` `mills` `overshot` and `winch`; first-draft tuning numbers, questions 131001 to 131006, as built until a playtest.
