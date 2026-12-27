# Iron ore and slate

- Pull request: 982
- Files: `assets/textures/blocks/` (slate_top, slate_side, slate_rubble, dry_stone_slate, dry_stone_moss_slate, dry_stone_clay_slate, hematite_ore_top, hematite_ore_side, hematite_ore_rubble, limonite_ore_top, limonite_ore_side, limonite_ore_rubble), `assets/textures/items/` (hematite_ore, limonite_ore, slate_rubble, slate_slab), `assets/models/voxel_items_iron_slate.json`
- How: drawn by `tools/ground/iron_slate_textures.py` (wrapping noise and lines in numpy; the rubble and dry stone faces are the game's own shale textures with their stones recoloured) and `tools/items/iron_slate_art.py` (voxel cells rendered by `tools/items/voxel_icons.py`); run both from the repository root.
- Third-party material: none
- Changes to third-party material: none
