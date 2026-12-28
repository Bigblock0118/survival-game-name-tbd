# Sea places: swan, mullet, anemones, sponges and sea fans

- Pull request: 1045
- Files: `assets/textures/entities/plant_anemones_mature_*.png`, `plant_sea_sponges_mature_*.png`, `plant_sea_fans_mature_*.png`, `surface_coat_mute_swan.png`, `surface_coat_young_mullet.png`; `assets/textures/items/anemones_raw.png`, `anemones_cooked.png`, `sea_sponge.png`; the new entries in `assets/models/voxel_plants.json` and `voxel_items_sea.json`; the swan, mullet, gannet and shoal models built in code (`scripts/entities/animal_models.gd`, `scripts/world/bank_life.gd`)
- How: the plants and item models are built voxel by voxel and their icons and coats drawn by `tools/items/sea_places_art.py`; the far pictures are drawn from those models by `tools/plants/far_sprites.py`; the animals are boxes put together in GDScript. Sounds are the game's existing clips.
- Third-party material: none
- Changes to third-party material: none
