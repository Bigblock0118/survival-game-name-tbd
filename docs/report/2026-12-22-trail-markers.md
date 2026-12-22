# Trail markers (2026-12-22)

Asked for by Block: simple, easy ways to mark trails for getting home and travelling.

## What was there

No marker in the world: map signs live only on a map page, paint marks go on rock faces, and worn trails take many passes.

## Built

- **Cairn:** C with a stone (rubble or a knapping stone) sets it to stack a cairn; right-click the ground, then more stones onto it, up to five, and a sixth laid on top as a pointer the way you face. E takes stones back.
- **Marker stick:** C with a stick, right-click the ground: it leans the way you face; tie cut grass, birch bark or cloth (dyed keeps its colour) to the top. E pulls it up.
- **Blaze:** right-click a standing tree with a flake, knife or axe: a pale patch facing you that greys after a season and grows over after two years; two a tree.
- **Night torch** (added after Block chose all five): right-click a torch onto a cairn or marker stick; it burns there as an ordinary torch set down, lights the trail and E takes it back.
- **Home arrow:** a live minimap (bark or slab map in the off hand) points to your camp from the page's edge when the camp is off the page, with the distance; on the page it shows the camp sign.
- Slab and bound maps record cairns and sticks with a new "Trail marker" sign, which players can also mark by hand.
- Field guide page "Marking a trail"; target box and right-click lines; voxel models.
- Questions 2110 to 2115.

## Tested

- New smoke step `smoke_trail_markers` (cairn, stick, blaze, views, hints, maps, torches in markers, the minimap's home pointer); `smoke_systems`, `smoke_map_signs` pass.
- `smoke_target_hints` golden updated on purpose: 19 looks changed, all rubble "fitted" lines (the C hint now names the cairn) and blades aimed at trees (the new blaze line).
- Preview rendered with the game's light and trees (lavapipe, Forward+): `/mnt/project-files/previews/trail-markers/trail_markers_v1.png`, and at night with torches plus the minimap arrow: `trail_markers_night_v1.png`.
