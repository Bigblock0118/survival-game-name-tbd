# Building round 3, part C: wood type on building blocks (2026-12-28)

Branch `claude/project-thread-1owzwu`, pull request 1124. Agent: Claude Code, owner Block.

What changed:
- A `wood` property on the log, rough log, plank, floor and stair blocks (`data/blocks.json`), one state per wood.
- `Shapes.place` and `Shapes.plan` take the wood from the stack (`Shapes.wood_of`, `Shapes.with_wood`, `BlockRegistry.with_property`).
- `data/textures/wood_blocks.json`: each wood's colour and the neutral grain pictures per group; `BlockTextures` writes a tint per face into the mesh table (stride 9) and `ChunkMesher._col` applies it.
- A rough log's side is the tree's own bark.
- New neutral pictures `wood_*.png` made by `tools/items/wood_block_art.py`; `docs/release/provenance/2026-12-28-wood-blocks.md`.
- The timber house's framed walls (pull request 1074) have the property too: per-wood strips `wood_frame_<wood>.png` made by `tools/items/wood_frame_art.py` keep the daub and recolour the frame.
- New smoke step `smoke_wood_blocks`; the plank and rough log steps no longer expect one state per type.

Why: Block, 2026-12-28: "all wood building materials should have color and texture to match the tree they come from".

Left for later: icons and ground models by wood, doors, beams, posts and ladders, a grain pattern per wood.
