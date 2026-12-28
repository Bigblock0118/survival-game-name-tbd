# Cattle, halter, yoke and calf

- Pull request: this one (step two of cattle)
- Files: `assets/textures/entities/surface_coat_cattle.png`; `assets/textures/items/rope_halter.png`, `ox_yoke.png`, `aurochs_calf.png`; `assets/models/voxel_items_cattle.json`; the box models in `scripts/entities/cattle_models.gd`
- How: `python3 -I tools/items/cattle_art.py` draws the items from cells and makes the coat from the game's own wolf coat (`surface_coat_wolf.png`) by moving its shading to pale cream; the animals are boxes built in code
- Third-party material: none added
- Changes to third-party material: none
