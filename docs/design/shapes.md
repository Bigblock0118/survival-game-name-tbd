# Shapes, posts and support (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Shapes (M5 step 2, first draft): non-cube block states (`shape` in `data/blocks.json`, boxes in 1/16 m) drawn by the mesher's shape pass, collided with by `VoxelMover` (`VoxelWorld.cell_blocks_box`) and hit by `VoxelRaycast`.
  A shape is never solid and is placed and taken down as a whole 1 m block (`Shapes`); the item it came from is kept in the block's per-block data.
  Placed building parts need support (gravity, decided by Block): a solid block top or a post (`carries`) below; when that goes, the part falls as its item in Settling's waves.
  Natural terrain doesn't fall this way.
  First shapes: the wooden post (hewn from raw timber with an axe) and leaf-litter bedding (gathered with E under oaks and birches, `LeafLitter`; sleeping on it spares the bare-ground penalty).
