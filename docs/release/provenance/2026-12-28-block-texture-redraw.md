# Block faces redrawn from shapes

- Pull request: PRNUM
- Files: `assets/textures/blocks/` (dirt, subsoil, gravel, granite, limestone, speleothem, dry stone walls, plank and wood plank faces, and the dirt under the grass, forest floor, heath, trail and packed earth sides)
- How: generator scripts. `python3 -I tools/ground/macro_textures.py SRC_DIR` (SRC_DIR holds the earlier block pictures), `python3 tools/items/plank_parts_art.py --faces`, `python3 tools/items/wood_block_art.py` and `tools/caves/speleothem_texture.py`. The Material Maker trial graphs in `tools/materials/` are not in the game.
- Third-party material: none in the game. The trial graphs were exported with Material Maker 1.8 (RodZill4, MIT licence), used as a tool only.
- Changes to third-party material: none
