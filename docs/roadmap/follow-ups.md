# Follow-ups from M2, M3.1 and M3

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

## Follow-ups from M2

- Move crafting from pattern-based to action-based once the core systems are fleshed out, as Block decided for M2.
  - **Knapping and carving now happen on the piece in the world (asked for by Block, 2026-12-19 playtest; branch `claude/project-thread-0m92i6`).** E opens a short list by the crosshair to choose what to make (decided by Block, question 780), the outline is placed on the piece (R turns, Shift+R mirrors, right click moves) and struck off there; the crosshair box shows quality and risk.
    Still in the crafting window: weaving and coil pots (question 781, open); whether the window's knapping parts go (question 782, open).
    **Decided (Block, 2026-12-20, Q781):** weaving and coil pots move into the world now, worked on the piece like knapping (`CraftInWorld`), without waiting for a knapping playtest; not built yet.
    **Decided (Block, 2026-12-20, Q782):** the crafting window (`CraftPanel`) goes entirely in the same work that moves weaving and coil pots into the world; what still opens it (the F6 debug path) uses the in-world list instead.
- **Drying (decided by Block):** moved into M4 (decided by Block); see "Drying" under M4 Fire.
- Nettle patches should regrow.
- Breaking chert in the ground yields knappable nodules sometimes (answered by Block, 2026-12-17, question 1): **first draft built** on `claude/answers-crafting`.
  Each chert cell broken has a 20% chance (`quarried` on the nodule in `data/items.json`, `Salvage.quarry`) to free a sound nodule; the cell still turns to rubble.
- A workpiece resting on a log stays where it is if the log is cut up underneath it.
- Knapping and carving play the held tool's motion behind the crafting panel (question 177); the panel itself shows no hands.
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
