# Food drawn cooking on the fire (2026-12-20)

Asked for by Block (2026-12-20): "When cooking on a firepit all food models should display either on a spit or on the stones around it."
Branch `claude/project-thread-7bp2se`.

## What the player sees

Before this, food put on a fire wasn't drawn at all: it vanished until you took it off.
Now raw fish and meat hang on a green-wood spit over the flames, resting in two forked sticks pushed into the ground outside the ring.
Roots, flatbread dough, shellfish, grubs and eggs lie on the ring stones, along the ring, each resting on the stone under it.
Each portion is its own voxel item model: raw, then browning from halfway through its cooking, then its cooked model.
Flour shows as a pale flatbread of dough until it is baked.
The spit and its sticks appear only while fish or meat is on.
The field guide's fire page says where food goes.

## How it works

`CookViews` (scripts/entities/cook_views.gd), called from `FireMeshes._fire_rest`, lays out the fire's `cook` list: spit foods (`cook_on_spit` in `data/fire.json`) spaced along the spit, turned across it when they don't fit and drawn smaller if needed, and the rest shared between two arcs of the ring either side of the spit, each set on a height field of the campfire model's stones and ash (`CookViews.ring_heights`).
`VoxelItems.tinted_mesh` gives the browning and dough looks, shared per look; `VoxelItems.box_bounds`, `part_cells` and `scene_cell` are small readers for the layout.
`Fires.cook_look` (raw, browning from `SEAR_AT` 0.5, cooked) and `Fires.cook_looks` let `Fires.step_all` mark the fire changed when a portion browns, so the view is redrawn, and co-op clients get the fire, only then.
Render cost: one MeshInstance3D per portion with a shared mesh, one cached spit mesh, none past 40 m.
`GameData` checks that every `cook_on_spit` entry is a food that cooks.

## Tests

`tests/smoke_cook_views.gd` (step `smoke_cook_views`): every cookable food has a model raw, browning and cooked; fish and meat go on the spit and the rest on the stones, raw or cooked; 1 to 9 portions stay on the spit between its posts or rest on their stone without piling up, on the pack ring and the built ring; the spit is drawn only with spit food; draw distance set; looks change halfway and `Fires.step_all` marks the fire changed when they do.
Preview: `/mnt/project-files/previews/cook-views/cook_preview_v1.png` (shot script beside it).

## Left open

Questions 1290-1292: which foods go on the spit, whether the spit should be a crafted piece, and charring food left on.
