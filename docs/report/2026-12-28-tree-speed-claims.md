# Tree claims from a speed audit, checked (2026-12-28)

Block pasted a speed audit.
Only its tree claims are checked here, against `main` at eadfe79b.
Nothing in the game changed.

## The claims

- **"The oak and birch models are 170,060 and 112,788 triangles" (lighter ones 93,044 and 66,118).** The counts are right, but the game no longer draws those four files.
  All 15 species are drawn from the voxel trees, and `EntityViews.prewarm_models` skips the older models.
  They are still needed as the shapes the voxel oak and birch are made from (`tools/trees/dump_tree_shapes.gd`), so they must not be deleted.
  The export preset takes all resources and doesn't leave them out.
- **"`EntityViews._faded_tree_mesh` throws away LODs and shadow meshes".** True of the code for a `.glb` tree, and no standing tree takes that path.
  A voxel tree returns before it, and the voxel meshes have no LODs or shadow mesh of their own (`tools/trees/save_voxel_trees.gd`).
  The four older tree models also import with LODs turned off.
  So the suggested fix changes nothing for trees.
  A shadow mesh would not be used for them anyway: Godot 4.8 uses it only for a material whose shader never moves a vertex or discards a pixel, and the tree shaders do both.
- **"10.7 million triangles in the shadow pass for 61 trees".** That was measured on 2026-12-23, before the voxel trees.
- **"A simple shadow shape per tree would cut tree shadows".** Today each voxel tree's shadow is thrown by its light copy.
  The triangle saving is real; see below.

## Shadow triangles, counted

A grove of 49 trees (oak and spruce in turn) on flat ground at noon, drawn under lavapipe with the look-development stage's lighting.
Triangle counts don't depend on the graphics card; frame time was not measured.

| Shadows thrown by | Triangles in the view | Triangles in the shadow pass |
|---|---|---|
| Block trees' light copies (today) | 2,154,000 | 1,454,000 |
| Trunk and a few blobs per tree (rough try) | 2,154,000 | 46,000 |
| Nothing (ground and person only) | 2,154,000 | 21,000 |
| Painted card trees | 147,000 | 161,000 |

The rough blobs made the crowns darker and flatter, because the leaves sit inside the blob that shades them.
So a blob shadow shape as tried is a change of look.

## What a third block-tree copy could weigh

Leaf triangles only, made with `tools/trees/voxel_trees.py`'s own steps at bigger leaf cells (not saved or drawn):

| Leaf cell | Oak | Spruce |
|---|---|---|
| 0.2 m (today's light copy) | 13,300 | 49,800 |
| 0.4 m | 3,200 | 9,100 |
| 0.6 m | 1,400 | 3,200 |

The wood is the other part: about 25,000 triangles of the oak's light copy and 22,000 of the spruce's, so a third copy would also need much simpler wood.

## Block trees or leaf cards

The audit's budget is 6,000 to 12,000 triangles for a close tree and 1,500 to 3,000 for a farther one.
The voxel oak is 80,000 close and 38,000 light, the spruce 249,000 and 72,000.
The trial card oak and spruce are about 3,800 and 2,300, and their shadow pass in the grove drew about a tenth of today's triangles.
Their see-through leaves cost pixel work that triangle counts don't show, and it has not been measured.
Card trees still lack seasons, a far view and felling, need Kyle's yes, and would depart from Block's blocky voxel art rule.

## Not checked here

The audit's other items (items and plants, shadow map size, scaling, water and block shaders, meshing, HUD, remeshing, memory) are not tree work and were left alone.
