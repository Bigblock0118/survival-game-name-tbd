# Birch and oak back to the pack models (2026-12-19)

Block, 2026-12-19 04:09 UTC: "use the last tree models"; branch `claude/project-thread-kezgxs`.

- The `tree.birch` and `tree.oak` entries in `data/textures.json` name the v04 pack models again (full model near, lighter model further out), with the far views and numbers they had before PR 275.
- `tools/trees/bake_impostors.gd` and `tests/smoke_tree_pack.gd` are back to the pack trees.
- The voxel birch and oak stay in `assets/models/voxel_scenes.json`, unused; the code that can draw them (`EntityViews.is_tree_path`, `pack_tree.gdshader` `use_vcol`) stays.
