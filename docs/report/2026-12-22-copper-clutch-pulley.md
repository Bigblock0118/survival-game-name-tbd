# Copper clutches and belt pulleys (2026-12-22)

Asked for by Block (question 1737 (d), on a card: copper clutches and pulleys too, so a whole run can carry 15 kW).

- New drive pieces `copper_clutch` (4 copper ingots, a plank, 4 stakes) and `copper_belt_pulley` (3 ingots, 2 stakes), cast in sand mould stages like the copper shafts, carrying 15 kW (`carries_w`), so a run of copper pieces carries 15 kW end to end.
- They lay, throw and belt like the wooden ones (`DriveTrain.kind_of_item`); the target box names them by item.
- Art (`tools/items/power_art.py`): copper clutch halves with the sliding half filed bright, a cast copper pulley wheel, icons and ground models; `DriveViews._metal` picks the copper parts for clutches and pulleys too. Preview `previews/power/copper_clutch_pulley_v1.png`, approved by Block.
- Field guide "Shafts, belts and machines" page names them with the copper shafts and gear boxes.
- Tests: `tests/smoke_power.gd` (recipes cast from ingots, drive kinds, 15 kW, copper parts drawn).
