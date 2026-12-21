# Placed pieces drawn too pale (2026-12-21)

Asked for by Block: pieces such as the mortar, compost bin, spinning wheel, tool rack, crushing stone and juice press drew about twice as pale as the same colour on a ground item or icon ("the press and pail need to be darker coloured").

Cause: `VoxelShapes.mesh` (and `MillViews`, `DriveViews`) dimmed each colour by `VoxelItems.SEEN` and then also ran `linear_to_srgb()` on it, "to undo" the sRGB to linear step in `VoxelItems.grid_mesh`.
The ground items need no undoing: their dimmed colour is a `source_color` shader uniform, so the shader turns it from sRGB to linear itself.
The result was a placed piece drawn at `colour x 0.66` as a linear value, where the ground item is drawn at `srgb_to_linear(colour x 0.66)`: about 2x as bright for mid tones (wood 0.33 against 0.09).
`WorkpieceModels._toned` had the same mistake (vertex colours handed to the shader without the linear step), so knapping and carving pieces were pale in the same way.

Fix: `VoxelItems.seen(c)` gives the dimmed sRGB colour; `VoxelShapes.mesh`, the mill and drive parts pass it to `grid_mesh` as it is; `_toned` turns it linear.
No numbers were retuned: `SEEN` 0.66, the grass tone 0.6 and the per-model colours are as before.

What depends on the old look (all draw darker now, by the same factor, so their relations to each other are unchanged):
- Every `VoxelShapes` piece: `StoreVoxels` (mortar, compost bin, pit liner, drying rack, pit bundles), `RackModels` (clothes and tool racks, loom), `SpinningWheelModel`, `PoundingVoxels` (crushing stone, threshing floor), `TrapVoxels`, `SapViews`, `FireMeshes` (lay, tinder, stones, coals, pot packing), `HaulerMeshes`, `CookViews`, `BeeNestViews`; mill and drive parts (`MillViews`, `DriveViews`); workpieces (`WorkpieceModels`).
- Not touched, so no change: ground items (box and cell models), held items, plants, trees, tall grass, animals and `VesselModels` (they use `AnimalModels` textures with their own tint; the birch-bark pail's tint was darkened by hand in the juicing branch and stays as it is there).
- Pieces that replace the material (fire coals, and the fire's pot packing and heated stones, which use `EntityViews._surf` or the flame shader) don't use this tone and are unchanged.

Checked on lavapipe with Forward+ and the game's light (midday): `/mnt/project-files/previews/placed-colour/` (swatches four ways, the real placed pieces, and real ground items beside them, before and after).
New smoke step `smoke_placed_tone` (placed vertex colour equals the ground item's linear albedo; the same for a mill part); `smoke_craft_look`'s cortex check follows the workpiece fix.

Second step, asked for by Block ("the items should all be similar shading", question 1581 answered): ground items made of coloured cells were drawn at the full icon colour with no `SEEN` dim, so they sat lighter than the flat-colour ones.
`VoxelItems._cells_mesh` now takes `dim` for them (items through `mesh` and `tinted_mesh`, and the hauler scenes); every ground item, held item and placed piece of one icon colour now draws alike.
Not dimmed: wild cereal plant scenes, campfire scenes, tall grass clumps and trees (their tones were set by eye in their own passes; tall grass reads the scene cells itself, so it is unaffected).
Previews `placed_colour_v2_*` in the same folder (main above, this branch below).
Questions 1580 and 1581 are answered (`docs/questions/q1580-placed-colour.md`): Block approved the previews (2026-12-21).
