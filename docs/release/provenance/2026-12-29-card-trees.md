# Card trees: leaf pictures, shapes and far views

- Pull request: 1158
- Files: `assets/models/trees/card/` (leaf pictures, meshes, far pictures), `docs/concepts/card-trees/`
- How: the leaf pictures are painted by `tools/trees/paint_card_leaves.py`; the shapes are built by `tools/trees/save_card_trees.gd` from the game's own tree shapes; the bark is the game's own `assets/textures/entities/bark_*.png`, tinted in the shader; the far pictures are baked by `tools/trees/bake_voxel_trees.gd`; made with an AI assistant.
- Third-party material: none.
- Changes to third-party material: none
- Comparison pictures: `docs/concepts/card-trees/` are screenshots of the game's own renderer on a test scene, labelled and joined by script.
