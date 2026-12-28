# Follow-ups from M2, M3.1 and M3

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Follow-ups from M2

- Move crafting from pattern-based to action-based once the core systems are fleshed out, as Block decided for M2.
  - **Asked for again by Block (2026-12-28), for every craft:** the plan is in [hands-on crafting](hands-on-crafting.md).
  - **Knapping and carving now happen on the piece in the world (asked for by Block, 2026-12-19 playtest; branch `claude/project-thread-0m92i6`).** E opens a short list by the crosshair to choose what to make (decided by Block, question 780), the outline is placed on the piece (R turns, Shift+R mirrors, right click moves) and struck off there; the crosshair box shows quality and risk.
    **Decided (Block, 2026-12-20, Q781):** weaving and coil pots move into the world now, worked on the piece like knapping (`CraftInWorld`), without waiting for a knapping playtest.
    **Decided (Block, 2026-12-20, Q782):** the crafting window (`CraftPanel`) goes entirely in the same work that moves weaving and coil pots into the world; what still opens it (the F6 debug path) uses the in-world list instead.
    **Weaving and coil pots are worked in the world too, and the crafting window is gone (decided by Block, 2026-12-20, questions 781 and 782; first draft built on main).**
    A weave becomes a mat on the ground, woven crossing by crossing (left click over, right click under) with the pattern marked on the row being worked; a coil pot stands where the clay was laid and rises coil by coil, each coil's width set by how far out beside the pot you aim (`HandWorkModels`, `CraftInWorld.weave_target` and `coil_target`).
    Every path that opened the window, the loom's cloth included, opens the pick list by the crosshair; nothing in the F6 debug menu opened the window, so nothing there changed.
    Open choices: questions 1000 to 1003 (`docs/questions/q1000-hand-work-in-the-world.md`), all answered by Block on 2026-12-21: one click per crossing or coil, cloth on a loom woven on the loom's own upright web (built, branch `claude/project-thread-ooiaz7`), the coil's width from the aim, and no typed filter.
- **Drying (decided by Block):** moved into M4 (decided by Block); see "Drying" under M4 Fire.
- Nettle patches should regrow.
- Breaking chert in the ground yields knappable nodules sometimes (answered by Block, 2026-12-17, question 1): **first draft built** on `claude/answers-crafting`.
  Each chert cell broken has a 20% chance (`quarried` on the nodule in `data/items.json`, `Salvage.quarry`) to free a sound nodule; the cell still turns to rubble.
- A workpiece resting on a log stays where it is if the log is cut up underneath it.
- Knapping and carving play the held tool's motion as you work the piece in the world (question 177); the crafting panel that once hid the hands is gone (question 782).
  Since 2026-12-19 knapping and carving are worked in the world, so only weaving and coiling still play it behind the window.
- When a planned system is built, fill in its field guide page in `data/guide.json`: remove its `status`, and describe how it really works.

## Follow-ups from M3.1

- Flaws exist only in stone. Wood has none yet (knots would be the equivalent).
- A ruined carving leaves nothing; offcuts could matter once fire arrives (M4).
- When crafting becomes action-based, the recipes stay as they are: only how a cell comes off changes.

## Follow-ups from M3

- Rain and weather as a source of wetness (built with seasons and weather: rain soaks you slowly, up to 85 of 100): slow, gradual soaking, reduced by rain-resistant clothing.
- Clothing changes the comfortable temperature: first through basic hide and fur clothing, with hide work (see "Hide work" under "Tool stages"); the full clothing system is deferred.
- Eating and drinking from the inventory panel, not only the hotbar.
- Water safety (illness from stream water) is not modelled.
