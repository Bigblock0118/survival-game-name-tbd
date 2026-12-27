# Cut-stone block, fired-brick block and wooden ladder

- Pull request: see the pull request that adds `tools/items/stone_brick_ladder_art.py`
- Files: `assets/textures/blocks/stone_block.png`, `assets/textures/items/stone_block.png`, `assets/textures/items/brick_block.png`, `assets/textures/items/wooden_ladder.png`, `assets/models/voxel_items_stone_brick_ladder.json`
- How: generator script `tools/items/stone_brick_ladder_art.py`; run `python3 tools/items/stone_brick_ladder_art.py GENERATOR_DIR` from the repository root (the art generator folder holds `pottery_icons_voxel.py`). The fired-brick block reuses the existing brick wall faces; the wooden ladder's in-world model is built in code (`LadderVoxels`).
- Third-party material: none
- Changes to third-party material: none
