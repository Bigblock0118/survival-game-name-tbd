# Block faces redrawn from shapes

- Pull request: 1154
- Files: `assets/textures/blocks/` (dirt, subsoil, gravel, granite, limestone, speleothem, dry stone walls, plank and wood plank faces, and the dirt under the grass, forest floor, heath, trail and packed earth sides)
- How: Material Maker graphs in `tools/materials/`, exported and packed with `tools/materials/pack.py`; the wood plank and speleothem pictures remade from them with `tools/items/wood_block_art.py` and `tools/caves/speleothem_texture.py`.
- Third-party material: Material Maker 1.8 (RodZill4, MIT licence) as the tool, using its built-in nodes; no third-party pictures.
- Changes to third-party material: none
