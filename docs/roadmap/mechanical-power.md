# Mechanical power: shafts, gears, belts and machines (asked for by Block, 2026-12-21)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Block asked (2026-12-21): "add mechanical systems for crafting cordage, rope, threshing and crushing with the rotational power added".
It builds on the mills (`docs/roadmap/mills.md`), the hand threshing and crushing stone (branch `claude/project-thread-hzui8u`) and the spinning wheel's twine and rope (branch `claude/project-thread-pazmdo`), and makes powered versions of their hand work from their items.

- **Decided:** power reaches machines along line shafts, round gear boxes and across rope belts between pulleys (Block, question 1520, 2026-12-21).
- **Decided:** the powered crusher is a stamp mill: cams lift stone-shod stamps that drop on what the crushing stone crushes (Block, question 1521, 2026-12-21).
- **Decided:** the powered rope maker is a rope walk with a powered jack; the walk's length sets how much it lays at once (Block, question 1522, 2026-12-21).
- **Decided:** the powered thresher is a beater drum with a winnowing fan on the same drive, so clean grain comes out (Block, question 1523, 2026-12-21).
- **First draft, branch `claude/project-thread-p1xh7i`** (stacked on the mills branch `claude/project-thread-mcc1mf`): `DriveTrain` (shafts, gear boxes, pulleys, rope belts, networks, sharing the power), `Machines` (stamp mill, threshing drum, rope walk), `DriveViews`, voxel art from `tools/items/power_art.py` (preview `previews/power/power_v1.png` in the project files).
  How it works: `docs/design/mechanical-power.md`.
  Open questions 1524 to 1527 (`docs/questions/q1520-mechanical-power.md`).
- **Art approved:** Block looked at the voxel preview (`previews/power/power_v1.png`) and said "The art looks good" (2026-12-21).
- **Merged in:** the threshing and crushing branch (pull request 370: items' `crushes_into`, `threshes_into`, `winnows_into`) and the spinning wheel branch (pull request 368: `twine`, `rope`); each machine is checked end to end in `tests/smoke_power.gd`.
  Like the mills, nothing here goes to main before Block's playtest of the current fixes is done (Block, 2026-12-21), and it waits on those two pull requests.
- **Next step:** answers to 1524 to 1527, a field guide picture; then ready for review once the mills, cordage and threshing pull requests are in.
