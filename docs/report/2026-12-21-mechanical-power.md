# Mechanical power: shafts, gears, belts and machines (2026-12-21)

Asked for by Block (2026-12-21): "add mechanical systems for crafting cordage, rope, threshing and crushing with the rotational power added".
Branch `claude/project-thread-p1xh7i`, stacked on the mills branch, draft pull request.

- New items, each with a recipe (first step hewn with a copper adze or axe), a voxel icon and a ground model: `line_shaft`, `gear_box`, `belt_pulley`, `stamp_mill`, `threshing_drum`, `rope_walk_jack`.
- `DriveTrain`: shafts, gear boxes and pulleys laid in block cells and joined by facing ports, rope belts between pulleys, drive networks worked out from the entities and cached, the mills' power shared between the millstones and machines by what each asks, with friction per piece (Block, question 1520).
- `Machines`: the stamp mill (question 1521), the threshing drum with its fan (question 1523) and the rope walk (question 1522), stepped in the curing pass near players like the mills.
- `Mills.step` now takes the millstones' share through the network; a mill with nothing on its shafts grinds as before.
- Drawn by `DriveViews` from `tools/items/power_art.py`; moving parts only near the camera, no shadows, speed worked out every half second.
- Tests: `tests/smoke_power.gd` (step `smoke_power`).
- Open questions 1524 to 1527.
