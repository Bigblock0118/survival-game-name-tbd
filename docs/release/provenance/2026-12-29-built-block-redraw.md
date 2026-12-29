# Art provenance: wood, plant and built block faces redrawn (2026-12-29)

- Pull request or commit: 1313
- Created by: Claude (Claude Sonnet 5.6, Claude Code cloud session) for Block
- Models, textures or icons: 53 block faces (planks, beams, posts, logs, bark, thatch, wattle, hurdle, mat, blanket, bedroll, boughs, brush, beds, brick, stone block, slate roof, peat, plasters, heaps and beaver dams) and the framed walls built from them (7 faces and 17 strips, one for each wood).
- Method:
  - Material Maker 1.8 graphs written by Claude, one per face, in `tools/materials/` (the sources).
  - Exported with `tools/materials/export.gd` and packed with `tools/materials/pack.py`.
  - The framed walls are composed by `tools/items/timber_frame_art.py` and `tools/items/wood_frame_art.py`, the project's own scripts.
- Third-party sources: none; no third-party pictures went into any face.
  The graphs use Material Maker's built-in noise, shape, brick and weave nodes.
  Material Maker is MIT licensed and used as a tool; none of its own material library is included.
- Reference images: none.
