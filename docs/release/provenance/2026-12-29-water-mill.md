# Big water mill

- Pull request: 1310
- Files: `assets/models/mill_models_overshot.json`, `assets/models/power_models_winch.json`, `assets/models/voxel_items_water_mill.json`, `assets/textures/items/overshot_wheel.png`, `assets/textures/items/powered_winch.png`
- How: generator script `tools/items/water_mill_art.py` (run `python3 -I -B tools/items/water_mill_art.py` from the repository root); the piece-by-piece parts are boxes of the same model picked by `BuildPieces` from the frames in `data/hand_moves/water_mill.json`
- Third-party material: none
- Changes to third-party material: none
