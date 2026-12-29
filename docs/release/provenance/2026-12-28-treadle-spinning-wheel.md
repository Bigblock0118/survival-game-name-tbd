# Treadle spinning wheel and iron flyer

- Pull request: 1178
- Files: `assets/textures/items/iron_flyer.png`, `assets/textures/items/treadle_wheel.png`, `assets/models/voxel_items_treadle_wheel.json`, and the placed voxel model built by `scripts/entities/spinning_wheel_model.gd` (`build_treadle`).
- How: Generated procedurally by `python -I tools/items/treadle_wheel_art.py` using chunky voxel cells in the project's isometric icon style (Pillow only; delegates to `tools/items/voxel_icons.py` when NumPy is installed). The placed world model is built procedurally in code from `VoxelShapes` cubes.
- Third-party material: none
- Changes to third-party material: none
