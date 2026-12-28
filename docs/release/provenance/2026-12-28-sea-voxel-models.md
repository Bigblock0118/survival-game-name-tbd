# Sea animal models and bigger shellfish

- Pull request: PRNUM
- Files: `assets/models/sea/*.scn`; the shellfish entries of `assets/models/voxel_plants.json` and `assets/models/voxel_items_sea.json`; `assets/textures/entities/plant_*` and `assets/textures/items/*` of the sea's shellfish and shells
- How: generated procedurally. The animals by `python3 tools/animals/sea_animals_voxel.py` (with `voxel_sculpt.py` and `save_sea_models.gd`); the shellfish by `tools/items/shellfish_beds_art.py` and `tools/items/shellfish_art.py` (with `shell_shapes.py`); the far sprites by `tools/plants/far_sprites.py`. No photo or other picture was used.
- Third-party material: none.
- Changes to third-party material: none.
