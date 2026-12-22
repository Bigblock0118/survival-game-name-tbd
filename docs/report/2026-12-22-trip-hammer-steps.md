# Hammer steps at the trip hammer (2026-12-22)

Asked for by Block (question 1901 (c): the hammer steps of copper recipes done at the trip hammer).

- A cast copper head (axe, adze, pick, hoe, knife, chisel, tong jaws) on the trip hammer's anvil comes back with its recipe's opening hammer stage done, for 30 kJ (`Machines.hammer_recipe`, `hammer_stages`, `hammered`).
- The stack carries `hammered` (the recipe), `hammer_tq` (the machine's quality, counted as a hammer's would be) and `work` (the blows, as by hand, so annealing works the same); it is named "(edge hammered)" (`ItemDefs.stack_name`) and kept apart in stacks (`Inventory.same_kind`).
- Finishing it by hand starts past those stages (`Crafting.choose` calls `Machines.start_hammered`).
- Native copper is left to the hand: four things are made from it, so the smith chooses.
- Preview `previews/power/trip_hammer_steps_v1.png`; the hammered head keeps the cast model in the world.
- Field guide: the trip hammer paragraph.
- Tests: `_hammer_steps` in `tests/smoke_power.gd`.
