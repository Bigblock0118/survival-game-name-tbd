# Planks, stakes, pen hurdles and weirs (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Planks are split from raw timber with wooden wedges driven by a wooden mallet (the "drive" crafting tool).
  A bronze saw (tool action `saw`) cuts raw timber into 4 planks with no wedge instead of 2 (`saw_planks`; Block, question 3469 (a); `docs/design/copper-working.md`).
  A wooden mallet swung at lying raw timber with a wedge carried splits it into firewood at the best yield (0.9; `split.needs` on the mallet).
  Stakes (M5 leftovers, first draft) are pointed from poles; a pen hurdle (willow rods woven on 3 stakes) is placed like a panel only with a mallet carried (`drive_in`), and no land animal crosses one (`Animals.fenced_off`).
  Pen hurdles also stand in water, driven into the bed (right-click the water's surface; `Shapes.bed_block`): a wattle fish weir.
  Hurdle arms meeting at a basket fish trap or net in running water raise its catch (`Traps.weir_arms`, `weir_catch`; `data/animals.json` "weirs").
  Weir upkeep (Block, question 125; `Weirs`): a hurdle in water keeps per-block data `weir` (hour set or mended); its condition falls by `Weirs.wear_per_hour` (flow at the column; none in still water) and `Weirs.step` (from `cure_now`, chunks within `check_m` of players) washes worn-out ones out as items; withies right-clicked onto one (or the water over it) mend it (`Weirs.mend`).
  A hurdle woven on stakes of a wood that keeps in water wears more slowly (Block, question 3434): its rate is times `wood_mult` in "upkeep" (oak and alder 0.5, other woods 1), read from the "haft" (Stakes) part of the stack the placed hurdle keeps (`Weirs.stake_wood`; a kept stack with no parts wears as other wood), and its target line says "Its oak stakes keep in water" (`Weirs.describe`).
