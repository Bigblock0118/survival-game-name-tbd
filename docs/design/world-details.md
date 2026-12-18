# World details (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- World details (first draft): every stream starts at a spring pool in the hills (`VoxelWorld.springs`); the river has knee-deep fords with gravel bars and cobbles; reeds, rushes and sphagnum ring the ponds (`where: "marsh"`) and cattails grow in their shallows; cold water cools your core faster the deeper you stand (`water` section of `data/survival.json`); still pond water has a small chance per sip to make you ill for some hours unless boiled (`UnsafeWater`).
  Generated entities are placed per chunk column (`WorldGenerator.entities_for_column`, from the seed and the column data around it alone; trees cached per column, plant clumps per parent cell) with ids from the column (`GeneratedEntities.id_for`, above `GEN_BASE`; the player's own entities stay below it), and saves keep only the ones the player changed or removed (`GeneratedEntities`).
