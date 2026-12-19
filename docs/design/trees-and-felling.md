# Trees, tree shapes and felling (current design)

Part of "Current design" in `CLAUDE.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. This is how the game works right now: an early draft that may change. When a branch changes this system, it updates this file in the same pull request.

- Trees: oak, birch, pine and spruce, plus elm (by lowland water) and yew (understorey), added for bow staves.
  They are felled by technique: cut a notch on the side it should fall toward, then a back cut from the opposite side.
  The look of it (asked for by Block, first draft) is `FellingViews`: cuts and chips on the standing tree (`EntityViews._update_cuts`, from the tree's `cuts`), the whole tree going over on its hinge when felled (`EntityViews` keeps a tree's last state while it is being cut, `_chopping`, and starts the fall when its log is added with animation; the log shows once it lands), and stump and log details.
  `entity_textured.gdshader`'s `anchor` keeps bark still on a moving tree.

- Tree shapes (asked for by Kyle, first draft): `TreeModels` builds each standing tree from its species and id (a crooked branching skeleton under a shaded crown shell of leaf-card clumps, each shell clump joined to the nearest wood by a twig, `TreeModels.twig_to`, so none floats; Kyle; Scots pine grows in a stand form and an open form, its plated lower bark blending into the orange upper bark over a ragged band, `TreeModels.blend_bark`, asked for by Kyle); `EntityViews` adds the leaf cards, bee hollow and lean, and caches each tree's packed MultiMesh data by its shape signature so a change rebuilds only that tree.
  Birches and oaks are drawn from Block's birch and oak fix pack (Block went back to these from voxel trees, 2026-12-19: "use the last tree models") at every distance (`tree.<species>` models, sized to the tree's height by the full model and leaned; Block, question 142; their trunks widened or slimmed toward the tree's own radius by `TreeGirth`, a cached copy of the model per step under a `#girth=` path that `ModelMeshes.merged` builds, between the model entry's `girth` heights, used for drawing, the stump and the fall alike; the far view stays as baked; Kyle chose this, 2026-12-18), wild bee trees excepted: the full model within `EntityViews.TREE_NEAR_M`, its lighter version to `TREE_MODEL_M`, and beyond that a baked far view (`impostor` in the model's entry: albedo and normal atlases of 16 views made by `tools/trees/bake_impostors.gd`, drawn in the tiles as one quad per tree turning to the camera, `tree_impostor.gdshader`).
  The three hand over by an ordered dither over `TREE_NEAR_FADE_M` and `TREE_FADE_M` (`pack_tree.gdshader`, by each tree's distance from the camera), so a tree never changes as you walk up (Block).
  A new pack species needs its far view baked (run the tool, copy the printed numbers into `data/textures.json`).
  Trunks are 0.2–0.45 m in radius (Block, question 91), so big trees take more chops and each length bucked off a thick log gives more raw timber (`Gathering.buck_pieces`).

- Felling leaves a log (aimed at and reached as its own cylinder, `TreeLogic.log_ray_hit`, not its bounding box).
  Cutting the log gives **raw timber**, which replaced the billet (the item ID is still `billet`, so recipes and saves keep working).
  Raw timber is worked into tools and crafting items, or split into firewood (M4: drop it and swing an axe at it; split firewood seasons faster than whole timber).
