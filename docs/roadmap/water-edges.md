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
- **A shallow ring at the water's edge (decided by Block, 2026-12-20, question 920; first draft, branch `claude/project-thread-1630hu`).**
  The outermost ring of every river, stream, pond and lake (columns whose centre is within 1 m of the edge, fords too) is 0.5 m deep: a half block on the bed with water over it, so the bank tapers under the water as well as above it.
  Everything that reads the water by its column or its cells counts the ring as water (the water surface, the flow map, wading, drinking, filling, panning, maps, snow, sledges on ice, plant spread), and marsh plants are placed in it as well as in water a block deep (question 1020).
  Generated terrain at the water's edge changes, so save version 40.
- **A fall over a slanting lip is one smooth slanted sheet (decided by Block, 2026-12-20, question 921: his exception to the all-blocky look; first draft, same branch).**
  Where a river crosses a fall's lip at a slant to the grid, the water standing to the fall's top past the lip is drawn with its stepped faces moved onto one straight line across the river, so the sheet is one flat slanted face with a straight top edge (`FallSheet`).
  Only the drawing changes: the blocks, saves and every rule for water stay as they were.
  Generated falls only: water a player's dam spills over a slanting edge still steps (question 1021).
- **Banks fall away to meet a slope (asked for by Kyle, 2026-12-23; first draft on branch `claude/project-thread-a83c0m` (pull request 553)).**
  A pond, lake, stream or river on a slope held the ground on its downhill side level with its bank out to the edge of its shaped ground, where it ended in a sheer wall of bare dirt one to several blocks high, so the water looked perched on a ledge.
  The bank is now level for 3 m from the water and then falls 1 m in 3 m until it meets the hillside.
  Generated terrain beside water on slopes changes, so the save version goes up (52 on the branch; the open sea and sea life branches hold 51, the moor 53 and the wildwood 54, and whichever merges later takes the next free one).
  Not changed: a pond's own level (still the ground's height at its middle, less one), and two waters at different heights close together still step between them, more gently.
- Tests in `tests/smoke_water_edges.gd` (banks, banks on slopes, the mesher's faces, flow into cells), `tests/smoke_basins.gd` (the banks beside a fall's sheet) and `tests/smoke_shallow_edges.gd` (the shallow ring, what reads it, the slanted sheet).
- Before and after previews in `previews/water-edges/` and `previews/spring-water/` (project files).

## Not yet

- Open questions 1020 and 1021 (`docs/questions/q1020-shallow-edges.md`).
