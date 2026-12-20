# Shapes, posts and support (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Shapes (M5 step 2, first draft): non-cube block states (`shape` in `data/blocks.json`, boxes in 1/16 m) drawn by the mesher's shape pass, collided with by `VoxelMover` (`VoxelWorld.cell_blocks_box`) and hit by `VoxelRaycast`.
  A shape is never solid and is placed and taken down as a whole 1 m block (`Shapes`); the item it came from is kept in the block's per-block data.
  Placed building parts need support (gravity, decided by Block): a solid block top or a post (`carries`) below; when that goes, the part falls as its item in Settling's waves.
  Natural terrain doesn't fall this way.
  First shapes: the wooden post (hewn from raw timber with an axe) and leaf-litter bedding (gathered with E under oaks and birches, `LeafLitter`; sleeping on it spares the bare-ground penalty).
- Long pieces (asked for by Kyle, 2026-12-20; first draft): a type with the `end` property (foot, head) is two blocks long, lying on the ground, like a door is two blocks tall.
  The block you place is the foot; the head is one block on along its facing, away from you (`Shapes.facing_step`: north is -z, east +x).
  Placing needs both blocks clear and supported; both ends are taken down and fall together (`partner_block`, `base_block`), and the item is kept on the foot.
- On a half-height step (Block, 2026-12-20): a piece aimed at a step goes into the block above it and stands on the step, reaching down, lying on it or (a door) over a threshold; `Shapes.supported(world, b, s)` counts the step, and a two-block-long piece needs both ends alike. See `docs/design/half-steps.md`.
  The woven reed mat is the first: bed-sized, 1 m by 2 m.
  A mat saved before it had properties (`woven_mat`) loads as a lone foot (`BlockRegistry.id_of_saved`), so old saves still load.
- Sleeping on bedding (asked for by Kyle, 2026-12-20; first draft): E on any bedding piece (leaf litter, reed mat, down bedroll) lies you down on it and sleeps, under the same rules as Z (`Interactions` → `PlayerSurvival.sleep_in_bed`).
  You are moved to the middle of the whole piece, on its top (`Shapes.lie_point`), so the bedding counts wherever you stood beside it; the crosshair box shows "[E] Lie down and sleep", or that you're not exhausted enough yet.
  The host's answer carries `lie_at`, and the player (or a co-op client, through `main._on_net_result`) is put there.
- Better beds rest you faster (decided by Kyle, 2026-12-20; numbers a first draft): a bedding item's `bed_rest` multiplies how fast sleep takes exhaustion away (`Survival.step`, vitals `bed_rest`, set by `Shapes.bed_rest` when you lie down).
  The bare ground and leaf litter are 1 (Kyle: the reed mat is the first real bed other than the floor), the reed mat 1.25, the down bedroll 1.5; collapsing from exhaustion is always 1.
  With Block's six hours on the bare ground (2026-12-20), a full night's sleep takes 4.8 hours on the mat and 4 on the bedroll.
  The crosshair box says how much faster a bed clears exhaustion.
