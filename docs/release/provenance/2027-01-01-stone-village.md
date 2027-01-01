# Stone village pieces: dark stone, cobble paving and iron bars

- Pull request: 1355
- Files: `assets/textures/blocks/dark_stone_block.png`, `cobble_paving.png` and `wrought_iron.png`; `assets/textures/items/` icons of the same names and `iron_bars.png`; `assets/models/voxel_items_stone_village.json`
- How: the block faces are Material Maker graphs in `tools/materials/` (`dark_stone_block.ptex`, `cobble_paving.ptex`, `wrought_iron.ptex`), exported with `export.gd` and packed with `pack.py`; the icons and ground models are drawn by `tools/items/stone_village_art.py`
- Third-party material: none
- Changes to third-party material: none
