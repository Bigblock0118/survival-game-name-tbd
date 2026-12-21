# The mill's power output, the clutch, wooden shafts and faster mills (2026-12-21)

Asked for by Block (2026-12-21, question 1473): "Mill should have a rotational power output for shafts gears or ropes and can power any other machinery, when milling it uses all power itself so a clutch is required to disconnect."
With Block's answers to questions 1472 and 1527 (faster mills and machines) and 1524 (shafts and gears now, from wood and stone; metal ones carry more).
Branch `claude/project-thread-roeg1z`.

- A mill grinding grain keeps all its power for its own stones (`Mills.energy_j`); a mill with nothing to grind, or with its stones out of gear, feeds its shafts (`DriveTrain.feeds`). Machines no longer share a mill's power with its stones.
- New item `drive_clutch` with a recipe, voxel art (`tools/items/power_art.py`: frame, the driving half, the driven shaft, the sliding half, lever; round faces in 2.5 cm cells, preview `previews/power/clutch_v3.png`), icon and ground model: laid like a shaft; E throws its lever, hold E picks it up (new registry hook `take_step`). Thrown in beside a mill it lifts the millstones out of gear (`DriveTrain.clutched`); thrown out it parts the run. A throw slides the half over half a second, and thrown out the far half stands while the mill's half turns.
- Every drive piece carries at most its item's `carries_w` (3 kW for wood), and a network no more than its weakest piece (`cap_w`); metal pieces (15 kW) are planned.
- Shafts, gear boxes, pulleys and clutches are hewn with stone tools; the machines still need copper.
- Faster: grinding 80 kJ a kilogram (was 200), the stamp mill 15 kJ from 15 W, the thresher 6 kJ from 15 W, the rope walk 80 kJ and 8 kJ a lay from 10 W.
- Target box: the mill says when its stones are out of gear or that grinding takes all its power; a shaft says why it stands still; the clutch says whether it is thrown in.
- Field guide "Shafts, belts and machines" page: grinding comes first, the clutch, the wooden shafts' limit.
- Tests: `tests/smoke_power.gd` (`_clutch`, sharing checks changed to the new rule, the power limit, the clutch's view), `tests/smoke_mills.gd` (faster grinding). No save change: a clutch without `engaged` is thrown in.
- Open questions 1730 to 1733 (`docs/questions/q1730-mill-clutch.md`).
