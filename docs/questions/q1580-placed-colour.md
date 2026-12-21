# Questions 1580 to 1589

Raised by the placed-piece colour fix (2026-12-21, asked for by Block: placed pieces drew about twice as pale as the same colour on a ground item).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1580. **How bright should a placed piece be?** The fix makes `VoxelShapes` pieces (and mill and drive parts, workpieces) draw at exactly the brightness of a flat-colour voxel ground item of the same icon colour: the icon colour times `VoxelItems.SEEN` (0.66), which is what the code's own comment said it did.
      Before the fix an extra sRGB step lifted every placed colour to about twice the ground item's brightness (a wood brown of 150/112/74 drew as a light tan).
      Options: (a) **as built: match the flat-colour ground items** (recommended; a placed spinning wheel now matches its ground model); (b) match the voxel ground items made of coloured cells instead, which are drawn at the full icon colour with no `SEEN` dim and so sit between the old and the new look; (c) darker than the ground items.
1581. **Should the two kinds of voxel ground item share one tone?** Flat-colour box items are dimmed by `SEEN`; items made of coloured cells (`VoxelItems.grid_mesh`, albedo white) are not, so a cell item looks lighter than a box item of the same icon colour (seen in the 2026-12-21 swatch preview).
      Options: (a) **leave them (not asked for)** (recommended until Block has looked at both in play); (b) dim the cell items by `SEEN` too, which darkens every cell ground item, plant and scene model; (c) lift the box items to the cell items' tone.
