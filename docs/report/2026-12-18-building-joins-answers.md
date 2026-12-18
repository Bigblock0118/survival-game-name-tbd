# Building joins: Block's answers to questions 580 to 582 (2026-12-18)

Follows `2026-12-18-building-joins.md` (PR 236); branch `claude/project-thread-ff28v5`, visual only.

- Question 580 (Block chose a wall strip): a door or shutter with a post in line beside it gets a strip of the wall panel beside it, stretched from its end to the post's face, the door's full height (`BuildingJoins._post_strip`).
- Question 581 (Block chose to fill under corners): fills under a hip or valley corner follow its folded slab, one copy per half of the fold, each kept to the part of the wall's line under it (`_roof_tris`, `_line_across`).
- Question 582 (Block chose stacking): where the roof is still above a fill copy's top, another copy is stacked a block higher (`MAX_STACK` 3).
- Also: under a roof, fills run on over a post beside them to the post's middle, closing the gap over post tops under the eaves (seen in the previews).
- Tests: four new checks in `tests/smoke_building_joins.gd`.
- Previews: `building_joins_v5.png` in the project's previews folder.
