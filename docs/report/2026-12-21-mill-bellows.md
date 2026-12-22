# The mill bellows (2026-12-21)

Asked for by Block (2026-12-21, question 1473: the mill's power should drive bellows for furnaces, after the saw for planks).

- New machine `mill_bellows` (kind `bellows`, `Machines`): two leather bellows on a bench, worked in turn by cams on a shaft.
  It is set down only with a fire or furnace on the block in front of its nozzles, facing it, and takes its drive at the ends of the cam shaft.
  While that fire burns and at least 20 W reaches it (it asks for up to 250 W), it keeps the fire's blast 0.32 game hours ahead, as four hand pumps do, so a bowl or shaft furnace holds smelting heat with no one at the bellows (`data/survival.json` "machines" "bellows").
  It takes nothing in, and asks for no power while the fire is out.
- Recipe: a hewn beam with a copper edge first, a bench and posts, two leather bellows, tappet arms and cams, a fireclay pipe.
- Art (`tools/items/power_art.py`: `bellows.frame`, `bellows.cams`, `bellows.top`), icon and ground model; preview `previews/power/bellows_v1.png`.
  The cams turn and the two top boards rise and fall half a turn apart on the graphics card (`SpinParts` strokes).
- Field guide "Shafts, belts and machines" page: the mill bellows.
- Tests: `tests/smoke_power.gd` (`_bellows`: needs a fire to be set down, faces it, drive ports, takes nothing, keeps the blast up while turning, stands when the fire is out, picked up again; the bellows' views).
- Open questions 1738 and 1739 (`docs/questions/q1730-mill-clutch.md`).
