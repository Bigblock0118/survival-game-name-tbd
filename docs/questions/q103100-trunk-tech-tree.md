# Questions 103101 to 103103

Raised while making the drawn tech tree easier to follow (pull request 1031; asked for by Block, 2026-12-28, from his build 6 check sheet: "its too difficult to follow the tech tree through progression").

103101. **How the tree should look:** the tree had 434 boxes and 2,292 lines (1,572 of them tool lines, one tool feeding up to 167 boxes), finished goods on by default, and columns by making step with 45 unrelated boxes in one.
     Options: (a) a pruned trunk tree; (b) pick a goal and see only its steps; (c) five tracks with no panning; (a) plus (b)'s path on click.
     Recommended: (a) plus (b)'s path on click.
     **Answered by Block (2026-12-28 04:41 UTC, on a card): "A, plus B's path on click".** Only tools, stations and the materials leading to them are boxes, one line per real need, plain materials named in the box, finished goods off by default and listed under the box that opens them, and a tap on a box lights its way back and lists it in the panel.
     This replaces his answers to questions 91701 (finished goods on by default) and 91702 (a line from every tool that can do the work).
103102. **Which materials are named in the box instead of drawn as lines:** cordage, root lashing, twine, thread, cloth, planks, stakes, sticks, poles, billets, withies, cut grass, birch bark, sand and straw (`common_ids` in `data/discovery.json`), and which smelting steps are added to the trunk (`trunk_extra`, `extra_links`, `skip_links`).
     **As built until a playtest (Block's rule, 2026-12-24).**
103103. **The age stripe on a box and the length of the way list:** stone, copper, bronze and iron by rule (`eras`), and the "Needs" list in the panel shows at most 10 things a box opens.
     **As built until a playtest (Block's rule, 2026-12-24).**
