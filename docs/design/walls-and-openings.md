# Walls, doors and openings (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Walls and openings (M5 PR 1, first draft): a type can have a `facing` property (shape boxes written facing north, turned for the others; placed facing away from the player), `half` (a two-block piece: doors; both halves placed, taken down and falling together, the item kept on the lower half) and `open` (E opens and shuts it, `Doors`; open it uses `open_shape`).
  Every state has `seals` (stops air and heat for room checks; full solid blocks always, open pieces never) and `covers` (keeps rain off; full solid blocks) flags, read through `VoxelDefs.seals` and `covers`.
  Pieces: wattle panel, bark wall panel, hurdle door, plank door, plank shutter; each has `inset` (`middle` or `flush` against the far face, toggled with C before placing and sent as `inset` in the target; Block, question 82).
  A type with `model` (a `data/textures.json` model key) is drawn from Block's model instead of its shape or faces (Block, question 500: panels, doors, shutter, chimney, pen hurdle, drive fence): `BlockRegistry` tables `piece`/`piece_models` (-1 for a door's upper half), the mesher lists those states in its result's `pieces`, and `ChunkRenderer._set_pieces` draws them per chunk through `PieceModels` (placement by facing, inset and open).
  Its boxes still collide, seal and carry.
  A state name saved before a type gained a property loads with that property's first value (`BlockRegistry.id_of_saved`).
