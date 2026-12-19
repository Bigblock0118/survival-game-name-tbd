# Water at its edges: falls without gaps, water into half blocks, tapered banks (2026-12-19)

Asked for by Block (2026-12-19): "Water visuals need to be improved, notably the gaps in waterfalls; they also need to flow into partial blocks, and we still need banks tapered with half blocks."
Branch `claude/project-thread-wxlxwa`.

## What was wrong

- Water was drawn only against whole empty blocks.
  Where it met a half block's open upper half (half-block banks, the sand and rock halves beside a fall's sheet) or a dug block's open cells, nothing was drawn, so you looked straight into the water.
- A water block's top sits 0.12 m below its block (`WATER_DROP`), but the side of the water above a step stopped at the block line, so a light seam showed at the foot of every step and waterfall.
- The banks beside a fall's sheet dropped to the lower river's level right at the lip, so the sheet stood free above them with its sides open.
- Water side faces are drawn from both sides, so from above a fall over a slanting lip its stepped sheet stood up out of the surface like fins.
- `WaterFlow` only filled whole empty blocks: a dug step or a half block beside water stayed dry.
- Banks rose a full block (1.12 m) straight out of the water.

## What the player sees

- Waterfalls and the small steps between river reaches have no holes or seams; a fall pours from a notch in its ledge, with its banks standing to the top beside it.
- Water runs into a half block or a dug step at its level (cell by cell), never higher.
- River, stream and pond banks step down to the water on a half block (about nine in ten edge columns in the test map).
- Field guide: "Water, swimming and drowning" says water fills dug steps and half blocks too, and that banks step down on a half block.

## How it works

- `ChunkMesher`: the water branch draws 0.5 m quads against a subdivided neighbour's open cells; `_drop_below` lowers a side's bottom edge over a lowered surface below; `_water_cells` draws water cells (a bed half's upper half, a dug block water flowed into) with lowered tops; `_water_corner` counts a half-water column as half a block deep; `_cell_at` reads a cell next to a block.
- `water.gdshader`: a side face seen from behind (`FRONT_FACING` false) is drawn at a quarter of its alpha.
- `WorldGenerator._column_data`: `BANK_TAPER` 2.5 m and `BANK_DIP` 0.5 m lower the bank floor near rivers, streams, basin channels and ponds so it rounds to a half block at the edge; `fall_bank` keeps the bank floor at a fall's top for 1.5 m past the lip.
- `WaterFlow.wet_cells` / `fill`: which cells of a block water reaches (beside it at the same height or over it, spreading through the block's other open cells, never upward); a whole empty block still becomes one water block.
- Save version 38 (generated terrain beside water changes).

## Tests

- `tests/smoke_water_edges.gd` (new step `smoke_water_edges`): half-block banks, the mesher's faces against a half block, over a step and for a water cell, and water into a half block's upper half and a dug cell (not above its level, not away from water).
- `tests/smoke_basins.gd`: the banks beside a fall's sheet stand at its top.
- Full smoke test 4245 passed; the two failures in that run came from bumping the save version while it ran and pass on their own (`--only=smoke_review_two`).

## Previews

`previews/water-edges/falls_v1.png` and `banks_v1.png` in the project files (left: main, right: this branch), shot scripts `_shot_falls.gd` and `_shot_bank.gd` beside them.

## Open

Questions 920 (a shallow shelf under the water at the bank) and 921 (a fall over a slanting lip) in `docs/questions/q920-water-edges.md`; question 644 (plunge pool, spray and mist) is still open.
