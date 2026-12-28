# Voxel trees

- Pull request: 1085
- Files: `assets/models/trees/voxel/`, `data/textures/voxel_trees.json`, `data/voxel_trees.json`.
- How: cut into 10 cm cells by the scripts `tools/trees/dump_tree_shapes.gd`, `voxel_trees.py` and `save_voxel_trees.gd` from tree shapes already in the game (`TreeModels`, and the birch and oak pack models `silver_birch_attached_v04.glb` and `pedunculate_oak_attached_v04.glb`); colours sampled from the game's own bark and leaf textures; the branches inside the crowns and the even narrowing of the trunks are worked out by `voxel_trees.py`; far pictures rendered from the models by `tools/trees/bake_voxel_trees.gd`.
- Third-party material: none added; the birch and oak shapes come from the pack models already in the repository.
- Changes to third-party material: those two shapes were turned into voxels and re-coloured.
