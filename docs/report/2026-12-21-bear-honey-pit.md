# Bears keep off fire, honey starts mead and feeds recipes, pits take one or two (2026-12-21)

Asked for by Block (answers to questions 1331, 1332 and 1324, 2026-12-21).
Branch `claude/project-thread-6kltav`; no save version bump (new stack and entity keys are optional, `brew_combs` may now be fractional).

## What the player sees

- A lit fire keeps a brown bear away: it never raids or walks to a hive or wild nest with a lit fire within 8 m, and it won't charge, or breaks a charge off, when a lit fire burns within 6 m of you or of itself.
  Badgers are unchanged (a fire only lowers their odds).
- A container of liquid honey right-clicked onto a set-down container that is full to the brim with water (sealed) stirs the honey in by measure, up to two combs' worth (0.15 L a comb), and starts mead, which ferments in a week as before.
- Cooked meat, cooked fish or flatbread in one hand and a jar of honey in the off-hand, hold R: honeyed meat, honeyed fish or honey flatbread with no honeycomb, 0.15 L of honey each.
  The crosshair box for a workpiece step now shows the alternative the player has (honey, birch syrup) instead of always the base item.
- A driven pit holds one or two goats or sheep, not always one; E hauls them all out alive, and the pit's line says "caught 2 wild goats, alive".

## How it works

- `data/animals.json`: bear `fire_fear_m` 6, `hive_raiders` bear `fire_mult` 0, `drive_fences.pit_take` [1, 2] (validated in `GameData`).
- `Animals.charge_stopped_by_fire`, `HiveRaiders.fire_keeps_off`, `Herding.pit_count` and the multi-animal `Herding.haul_out`.
- `Bees.honey_brewable` and `Bees.pour_honey`, called from `Liquids.use_on_vessel`; `brew_combs` is a float.
- `LiquidUses` (new): a liquid with `use_l` in `data/survival.json` can be named in a recipe stage's `uses` or `alt`, counted by `Workpieces.missing`, drawn by `Workpieces._take`, and matched in `HandAssembly.match_recipe`.
  The four honey recipes list `honey` first in `alt`.
- Field guide: bees and honey, hive raiders, pit traps, driving a herd.

## Found on the way

- Food in the main hand is eaten on a right-click before the workpiece code is reached, so the honey recipes (the only recipes whose stock is food) can only be made in the hands (hold R), not laid on the ground.

## Tests

- `tests/smoke_bear_honey_pit.gd` (new step `smoke_bear_honey_pit`): bear raids and charges with and without fire (and a boar still charging), honey into a full jar by measure and its cap, the honey recipes in the hands, a pit of two.

## Still open

- Questions 1440 to 1444 (`docs/questions/q1440-bear-honey-pit.md`): fire distance, wounded bears, pouring between carried containers, whether abandoned honey comes back, the honey amount per recipe.
- Left alone on purpose: aurochs driven later (question 1323), a net hood for stings (question 1335).
