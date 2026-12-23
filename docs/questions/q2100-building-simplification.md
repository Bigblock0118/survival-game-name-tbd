# Questions 2100 to 2109: simpler building

Raised by the building review asked for by Block (2026-12-22: building is "overly complicated compared to other voxel games"; walls, roofs and beams "were very difficult to place well"; "lean into Vintage Story inspiration while keeping our realism").
The review is `docs/roadmap/building-simplification.md`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2100. **How far should building be simplified?**
      Options: (a) placement aids only: a green or red see-through copy of every wall piece, door and covering with the reason before the click, wall pieces continuing the line beside them, roofs swept along a row, every rule kept; (b) **(a), plus coverings placed directly like Vintage Story roofing on walls, posts, beams or the roof beside them, held within each covering's reach, with rafters kept for wide rooms and steep pitches** (recommended: it removes the rafter-every-other-block step, which Vintage Story doesn't have, and keeps materials, insulation, support and spans); (c) (b), plus full-block wall materials and level beams in one click; (d) something else.
      **Answered by Block (2026-12-22, on a card): (c), placement aids, roofs placed the Vintage Story way, full-block wall materials and level beams in one click.** Not built yet; the order of the work is in `docs/roadmap/building-simplification.md`.
2101. **Which way should a wall panel, door or shutter face?**
      Today it faces away from where the player stands.
      Options: (a) **it continues the wall line it is placed beside, copying the direction and middle or flush of the panel, door or post next to it; where you stand decides only a lone first panel** (recommended: like Minecraft and Vintage Story fences, which join their neighbours); (b) keep it as it is, with a preview; (c) by which side of the block face you aim at, like stairs in both games.
      **Answered by Block (2026-12-22, on a card): (a), a wall piece continues the wall line it is placed beside, copying the direction and middle or flush of the panel, door or post next to it; where you stand decides only a lone first panel.** Not built yet.
2102. **Should roof corners come by themselves?**
      Today C switches a covering between straight pieces and corners, straight by default (Block, question 210; Kyle, question 400, Block agreeing).
      Options: (a) **a covering beside two rows rising different ways becomes a hip or valley by itself, and a gable's overhang stays straight because only one row is beside it** (recommended: Minecraft stairs corner by themselves); (b) keep C.
      Changing it reverses Kyle's answer to question 400, so it needs both Block and Kyle.
      **Answered by Block (2026-12-23): (a), a covering beside two rows rising different ways becomes a hip or valley by itself, and a gable's overhang stays straight.** Block then said to keep the C key, since Kyle chose it in question 400: Kyle's answer stands, the code keeps C, and this is not built. Kyle's answer (question 400, C switches a covering between straight and corner pieces) is the one on record; Block's (a) is noted for when Kyle agrees to change it.
      **Answered by Kyle (2026-12-23): yes, (a).** Block (2026-12-23) and Kyle now both choose (a), so a covering beside two rows rising different ways becomes a hip or valley by itself, and a gable's overhang stays straight; this changes Kyle's answer to question 400 with Kyle's own agreement. First draft on branch `codex/automatic-roof-corners` (pull request 640): the shared preview and placement plan picks corners at compatible row meetings without Shift+C; next, review and playtest.
2103. **Should a wattle panel stay a 48-click weave?**
      Each panel is 12 rods, 3 poles and a 6 by 8 weave; the review's hut takes about 1,050 weaving clicks before a wall goes up (Vintage Story: 5 sticks make 5 wattle blocks in one craft).
      Options: (a) **one weave makes a stack of 4 panels from 4 times the rods and poles** (recommended: the same materials a panel and the same skill, a quarter of the clicks); (b) a shorter weave (2 rows) for each panel; (c) panels made by holding the left mouse button like steps recipes, weaving kept for mats, baskets and cloth; (d) keep it.
      **Answered by Block (2026-12-22, on a card): (a), one weave makes 4 panels from 48 willow rods and 12 poles.** Built on branch `claude/project-thread-1sjgjy` (`wattle_panel` in `data/recipes.json`, count 4; the place outline says "4 wattle panels take ..."). The hurdle door is unchanged.
2104. **What should C do?**
      It has six meanings by what is in hand (panel middle or flush, rafter pitch, roof corners, fitting stones, paint mark, snuffing a torch), and a fixed rafter pitch silently stops level beams until it is cycled back.
      Options: (a) **keep C, but show its current setting for the held item in the right-click line, and let a level end always make a beam whatever pitch is fixed** (recommended); (b) give building its own key for its settings; (c) keep it as it is.
      **Answered by Block (2026-12-22, on a card): (a), keep C, show its current setting for the held item in the right-click line, and let a level end always make a beam whatever pitch is fixed.**
      Built on 2026-12-22 (`CKeyHints`, `Beams.plan_to`; `docs/design/target-hints.md`, `docs/design/beams-and-roofs.md`).
2105. **When should full-block wall materials come?**
      The M5 plan (decided by Block) lists logs, cut timber, sod, packed earth and rough stone placed as full blocks; today walls are mostly thin panels, and only cut sod, cut dirt and cells (dry stone, cob, loose earth) fill a whole block.
      Options: (a) **their own branch after the placement aids, starting with wattle-and-daub blocks and wall logs** (recommended); (b) with option (c) of question 2100 only; (c) later, after the copper age.
      Block's answer to question 2100 (c) puts full-block walls in this plan; when in the order they come is still open.
      After roofs on walls, Block said "keep going" (2026-12-22), and the blocks were built next, as their own pull request, in the plan's order (as (a) suggests).
      **Answered by Block (2026-12-23, on a card): (a), their own branch after the placement aids, as built (pull request 484).**
2106. **How should roof pieces placed straight onto walls work?** (step 3 of option C)
      Options: (a) 1:1 pieces only, rising away from the player like Vintage Story roofing; a piece beside or above a roof piece copies its slope; thatch, bark and boughs reach 2 m from the wall, post or beam that holds them, sod 1 m; 1:2 and 2:1 roofs still go on rafters; (b) any pitch, with C cycling 1:2, 1:1 and 2:1 for coverings, so corners would have to come by themselves (question 2102, needs Kyle); (c) the first piece 1:1, then every piece copies the pitch of the roof piece it joins, so a rafter row sets the pitch.
      **Answered by Block (2026-12-22, on a card): (b), any pitch, C picks it.**
      Kyle has since agreed to automatic corners (question 2102, 2026-12-23); the temporary corner key (question 2108) is removed in that first draft.
2107. **How should a hewn beam tell a one-click level beam from a rafter?** (step 4 of option C)
      Options: (a) with the pitch on automatic one right-click lays a level beam from the clicked spot, in the direction faced, to the next thing it can rest on; with a pitch fixed by C it is a two-click rafter, and rafter poles stay two clicks; (b) a tap starts a two-click run as now, and holding right-click lays a level beam in one go; (c) keep two clicks for beams.
      **Answered by Block (2026-12-22, on a card): (a).**
2108. **Until Kyle agrees to automatic corners (question 2102), how are roof corners picked?** C becomes the pitch key for coverings (question 2106).
      Options: (a) Shift+C switches straight pieces and corners, straight first as Kyle chose in question 400; (b) wait for Kyle before building roofs placed onto walls.
      **Answered by Block (2026-12-22, on a card): (a), Shift+C.** Superseded by the joint decision in question 2102 once the automatic-corner branch merges.
2109. **How should the full-block walls be made?** (step 5 of option C)
      Options: (a) **from today's parts: a wattle-and-daub block from 2 wattle panels and 4 daub, a log block from 2 wall logs, a mud-brick block from 4 sun-dried mud bricks; turf is the sod block cut now; one click each, no facing** (recommended: the faces reuse the daub and log wall art, and one weave of 4 panels makes 2 blocks); (b) straight from raw materials: a wattle-and-daub block from 12 rods and 2 daub, a log block from 1 raw timber hewn, mud brick as in (a); (c) something else.
      **Answered by Block (2026-12-22, on a card): (a), blocks from today's parts.** Built on branch `claude/project-thread-1sjgjy` (pull request 484; `docs/design/early-building.md`, "Whole wall blocks").
