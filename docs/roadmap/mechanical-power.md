# Mechanical power: shafts, gears, belts and machines (asked for by Block, 2026-12-21)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

Block asked (2026-12-21): "add mechanical systems for crafting cordage, rope, threshing and crushing with the rotational power added".
It builds on the mills (`docs/roadmap/mills.md`), the hand threshing and crushing stone (branch `claude/project-thread-hzui8u`) and the spinning wheel's twine and rope (branch `claude/project-thread-pazmdo`), and makes powered versions of their hand work from their items.

- **Decided:** power reaches machines along line shafts, round gear boxes and across rope belts between pulleys (Block, question 1520, 2026-12-21).
- **Decided:** the powered crusher is a stamp mill: cams lift stone-shod stamps that drop on what the crushing stone crushes (Block, question 1521, 2026-12-21).
- **Decided:** the powered rope maker is a rope walk with a powered jack; the walk's length sets how much it lays at once (Block, question 1522, 2026-12-21).
- **Decided:** the powered thresher is a beater drum with a winnowing fan on the same drive, so clean grain comes out (Block, question 1523, 2026-12-21).
- **Decided:** shafts and gears can be built now from wood and stone, the machines still need copper (Block, question 1524, 2026-12-21).
  Metal shafts and gears can transmit more power than wooden ones (Block, 2026-12-21), so each shaft and gear gets a power limit by material.
  Built on main. `DriveTrain` limits each run to its weakest piece (3 kW wood, 15 kW copper).
- **Decided:** a mill has a rotational power output for shafts, gears or ropes, so it can drive any other machinery (Block, 2026-12-21, in the thread, with question 1473).
  While a mill is grinding it uses all of its power itself, so a clutch is needed to disconnect the grinding from the output.
  Mill power also drives a water-powered saw for planks, bellows for furnaces and a trip hammer for crushing ore (Block, question 1473: all three).
  The clutch, the saw, the bellows and the trip hammer are on main (pull requests 395, 421, 444 and 462, branch `claude/project-thread-roeg1z`; below).
- **First draft on main (pull request 369, branch `claude/project-thread-p1xh7i`):** `DriveTrain` (shafts, gear boxes, pulleys, rope belts, networks, sharing the power), `Machines` (stamp mill, threshing drum, rope walk), `DriveViews`, voxel art from `tools/items/power_art.py` (preview `previews/power/power_v1.png` in the project files).
  How it works: `docs/design/mechanical-power.md`.
  Open questions 1524 to 1527 (`docs/questions/q1520-mechanical-power.md`).
- **Art approved:** Block looked at the voxel preview (`previews/power/power_v1.png`) and said "The art looks good" (2026-12-21).
- **Merged in:** the threshing and crushing branch (pull request 370: items' `crushes_into`, `threshes_into`, `winnows_into`) and the spinning wheel branch (pull request 368: `twine`, `rope`); each machine is checked end to end in `tests/smoke_power.gd`.
  **Decided:** these go in for the next playtest (Block, 2026-12-21: "We can push those items in for the next playtest"), merged after the cordage and threshing pull requests they build on.
- **On main (pull request 395):** the mill's power output and the clutch (Block, question 1473: "Mill should have a rotational power output for shafts gears or ropes and can power any other machinery, when milling it uses all power itself so a clutch is required to disconnect").
  A mill grinding grain keeps all its power for its stones; a mill with nothing to grind feeds its shafts.
  A clutch (`drive_clutch`) is laid in a run like a shaft and E throws its lever; thrown in right beside a mill it lifts the millstones out of gear and sends the power down the shaft, elsewhere it joins or parts the run.
  Shafts, gear boxes, pulleys and clutches are hewn with stone tools now, the machines still with copper (Block, question 1524).
  Each piece carries at most its `carries_w`, 3 kW for wood, and a network no more than its weakest piece; copper pieces carry 15 kW (Block, question 1524: metal carries more).
  Mills and machines are faster (Block, questions 1472 and 1527).
  Previews `previews/power/clutch_v1.png` to `clutch_v3.png` (rounder faces and a sliding throw, Block's 2026-12-21 asks) in the project files.
  Block approved the clutch's look from `clutch_v3.png` (2026-12-21: "I like that model now").
  Block answered questions 1730 to 1733 on cards (2026-12-21): the clutch stays a piece in the shaft run, a mill with no grain feeds the shafts, the faster numbers stay until a playtest, and metal shafts and gears come sooner, in cast copper or bronze (question 1733 (b); `docs/questions/q1730-mill-clutch.md`).
- **On main (pull request 421):** the saw mill (Block, question 1473: a water-powered saw for planks): a sash saw that cuts raw timber into 4 planks a piece; preview `previews/power/saw_v1.png`; questions 1734 to 1736.
  On the same branch: cast copper shafts and gear boxes carrying 15 kW (Block, question 1733 (b)); preview `previews/power/copper_drive_v1.png`; open question 1737.
  Block answered questions 1734 to 1739 on cards (2026-12-22): 4 planks a timber, the same plank item for now, a copper blade, any fire for the bellows, which blow like steady hand pumping; and copper clutches and pulleys too, so a whole run can carry 15 kW (question 1737 (d), on main in PR 444).
  Block approved the looks of the saw mill, copper shafts and gear boxes, mill bellows and trip hammer from their previews (2026-12-21 evening, his time: "those look good").
- **On main (pull request 421):** the mill bellows (Block, question 1473: bellows for furnaces), which keep the fire in front of them blasting while the mill turns them; preview `previews/power/bellows_v1.png`; questions 1738 and 1739.
- **On main (pull request 421):** the trip hammer (Block, question 1473), which both crushes ore and hammers copper (Block, 2026-12-22, question 1900 (c)): it crushes what the stamp mill crushes and re-edges worn copper tools; preview `previews/power/trip_hammer_v1.png`; Block answered questions 1901 to 1903 (2026-12-22): it re-edges (built), and also draws ingots into new sheet and bar items for later recipes and does the hammer steps of copper recipes such as the saw blade (question 1901 (b) and (c), on main in PR 444); it hardens copper as by hand, and its numbers stay (`docs/questions/q1900-trip-hammer.md`).
- **On main (pull request 444):** copper clutches and belt pulleys carrying 15 kW (Block, question 1737 (d)); Block approved their look from `previews/power/copper_clutch_pulley_v1.png` (2026-12-21 evening, his time: "that looks good for now").
- **On main (pull request 444):** the trip hammer draws a copper ingot into a bar and a bar into sheet (Block, question 1901 (b); on a card: ingot to bar, bar to sheet); Block approved their look from `previews/power/copper_bar_sheet_v1.png` ("go ahead with those"); what they make is question 1904, answered by Block on a card: bar into drawn pieces (awls, fishhooks, nails, rivets, wire), sheet into riveted vessels (a copper pot or cauldron) and fittings such as hinge straps, each a new recipe with art; built on the same branch (nails, rivets, wire, awls and fishhooks from bar; strap hinges and a riveted copper pot from sheet; preview `previews/power/copper_from_stock_v1.png`), with what nails, wire and hinges do open as question 1905.
- **On main (pull request 444):** the trip hammer does a cast copper head's opening hammer stage, so finishing it by hand starts past it (Block, question 1901 (c)); preview `previews/power/trip_hammer_steps_v1.png` posted for Block's look.
- **On main (pull request 1104):** metal bars are drawn larger on the ground, 40 x 10 x 5 cm, and bronze and iron bars in their own colours (asked for by Block, 2026-12-28: "Make metal bars a larger model they look too small placed on the ground"; the before and after picture `previews/metal-bars/metal_bars_v1.png` OK'd by Block the same day: "looks good").
- **First draft on branch `claude/project-thread-jelka6` (pull request 1126):** bronze and iron sheets, nails, rivets, wire, pots and hinge straps show their own metal's colour on the ground and in their icons (Block, 2026-12-28, on a card: "Yes, colour them too"); preview `previews/metal-things/metal_things_v1.png` waits for Block's look.
- **On main (pull request 462):** nails, wire and strap hinges stand in for cordage, a little better (Block, question 1905 (a)): doors, shutters and boxes nailed and hung on copper, tool heads bound with wire.
- **Next step:** leather belts (question 1525) and a field guide picture.
