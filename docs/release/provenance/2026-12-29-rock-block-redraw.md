# Art provenance: rock and ore block faces redrawn (2026-12-29)

- Pull request or commit: 1295
- Created by: Claude (Claude Sonnet 5.6, Claude Code cloud session) for Block
- Models, textures or icons: the 61 block faces of sandstone, shale, slate, basalt, obsidian, chalk, flint bands, chert, weathered limestone, coal, the copper and iron ores, bog iron, the salt, sinter and sulphur crusts, drip stone, bedrock and the rock rubble.
- Method:
  - Material Maker 1.8 graphs written by Claude, one per face, in `tools/materials/` (the sources).
  - Exported with `tools/materials/export.gd` and packed with `tools/materials/pack.py`, which also builds the sinter sides from the new crust and dirt faces.
  - The flint pieces keep the layout made by `tools/ground/chalk_textures.py`, the project's own script.
- Third-party sources: none; no third-party pictures went into any face.
  The graphs use Material Maker's built-in noise and shape nodes.
  Material Maker is MIT licensed and used as a tool; none of its own material library is included.
- Reference images: none.
