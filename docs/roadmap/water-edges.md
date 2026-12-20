# Water at its edges: falls without gaps, water into half blocks, tapered banks (asked for by Block, 2026-12-19)

Part of the plan in `ROADMAP.md`. Record decisions, status and partly built work for this part of the plan here.

Block asked (2026-12-19): "Water visuals need to be improved, notably the gaps in waterfalls; they also need to flow into partial blocks, and we still need banks tapered with half blocks."
Branch `claude/project-thread-wxlxwa`.

## Built (first draft)

- **Gaps in waterfalls and steps.**
  Water was drawn only against whole empty blocks, so where it met a half block's open upper half (the banks beside a fall's sheet, half-block banks) there was a hole into the water.
  The mesher now draws water there in 0.5 m quads, and a water side over a lowered surface below (a step between river reaches, a fall's foot) reaches down to it, closing the light seam that showed there.
  The banks beside a fall's sheet stand at the fall's top for 1.5 m past the lip, so the sheet pours from a notch in the ledge instead of standing free with open sides.
  Seen from behind (from above the lip), a side face is faint, so a fall over a slanting lip no longer stands up out of the surface like fins.
- **Water flows into partial blocks.**
  `WaterFlow` fills cells as well as blocks: a dug block's open cells, or a half block's open upper half, fill where water stands beside them at the same height or over them, never higher.
  Water standing in cells is drawn like water blocks, with a lowered 0.5 m top.
- **Banks tapered with half blocks.**
  Within 2.5 m of a river's, stream's or pond's edge the bank floor dips half a block, so the ground steps down to the water on a half block before the full bank (about nine in ten edge columns in the test map).
  Generated terrain beside water changes, so save version 38.
- Plunge pools and mist (decided by Kyle, 2026-12-19, question 644; built 2026-12-20, asked for by Kyle; first draft): the river bed at a fall's foot is scoured deeper, by half the fall's drop (1.5 to 2.5 m more), in a round pool about 7 m across centred 2.5 m past the lip, with a gravel bed (`WorldGenerator.plunge_extra`, `PLUNGE_*`).
  Mist rises off the pool and white spray is thrown up where the sheet lands (`FallMist`, at the three nearest falls within 140 m, dimmed at night).
  Generated river beds change at falls, so save version 39.
  Not yet: the mist doesn't drift with the wind or wet the player, and nothing freezes in winter.
- Tests in `tests/smoke_water_edges.gd` (banks, the mesher's faces, flow into cells) and `tests/smoke_basins.gd` (the banks beside a fall's sheet).
- Before and after previews in `previews/water-edges/` (project files).

## Not yet

- The water's edge is still at least 1 m deep: a shallow 0.5 m shelf under the water at the bank would taper it under the water too (question 920).
  **Decided (Block, 2026-12-20, Q920):** the outermost ring of every river, stream, pond and lake becomes 0.5 m deep (a half block on the bed with water over it); not built yet (it needs the systems that read water depth at the edge checked).
- A fall over a slanting lip still steps a block at a time, like the rest of the blocky world (question 921).
  **Decided (Block, 2026-12-20, Q921):** where a river crosses a fall's lip at a slant, the falling sheet is drawn as one smooth slanted face, not stepped a block at a time (Block's exception to the all-blocky look for this case); not built yet.
