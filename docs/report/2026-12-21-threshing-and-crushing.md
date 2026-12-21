# 2026-12-21: threshing floors and the crushing stone

Asked for by Block ("add juicing, threshing and crushing"); he chose beat then winnow (question 1480) and a crushing stone (question 1485).
Juicing (question 1495: mash, then strain) follows on its own branch.

## Built

- `Pounding`, one helper for places things are laid on and beaten: the threshing floor and the crushing stone (entity type `pounding`; settings in `data/survival.json` "pounding"; design in `docs/design/pounding.md`).
- Threshing: right-click ears onto packed earth, rock, or a rawhide or woven mat lying on the ground; beat them with a stick, club, throwing stick or mallet into husked grain and straw; toss the husked grain in the new winnowing basket into clean grain and chaff, faster in a breeze and slower in a gale.
  Ears no longer grind in the mortar.
- Crushing: the crushing stone (knapped from a sandstone slab) is set down like the mortar; ore moved onto it from the old stone-surface recipe (same 4 ore into 3 crushed and 1 picked), and bones crush into bone meal, mussel shells into shell grit, and rubble into gravel.
- New items, each with an icon and a ground model (`tools/items/pounding_art.py`): husked einkorn and barley, straw, chaff, the winnowing basket, the crushing stone, bone meal and shell grit.
  Placed floors and stones are voxel meshes (`PoundingVoxels`).
- Uses: straw lines pits and goes in compost; chaff goes in compost; straw, chaff and shell grit temper clay; bone meal is a field fertilizer.
- Crosshair box and right-click lines (`PoundingHints`), Leads-to lines, and a field guide page "Threshing and winnowing"; the mining page describes the crushing stone.
- The mill hook `Pounding.work_step` lets a mill or powered machine add work with no player.
- An old save's crushed-ore workpiece (from the removed recipe) is turned back into its ore on load (`Workpieces.drop_unknown`); the save version is unchanged.

## Tests

- New smoke step `smoke_pounding`; the farming, mining, copper path and copper polish checks follow the move; the target-hints golden file changed only in the mortar's refuse lines.

## Open

- Questions 1481 to 1484 and 1486 to 1489 (`docs/questions/q1480-threshing-and-crushing.md`).
- The field guide page has no picture yet.
