# Grain domestication over generations of saved seed

- Task: T-0208 (Block's answer to question 2215 (a), `docs/questions/q2210-vintage-story-ideas.md`)
- Pull request: 1024 (draft, waiting for Block's art look)

## What changed

- Added `Domestication` (`scripts/gameplay/domestication.gd`) and `farming.domestication` in `data/soil.json`.
- Event-driven only: no per-tick work. Optional integer `line` lives on grain/ear stacks and crop entities (omitted at 0).
- Wired `Domestication` into `Inventory` (`same_kind`, `label`), `Reaping.keep` (shatter scales linearly down to 0), `Farming` (`sow`, `harvest`, `crop_info`), `Pounding.work_step`, and `Machines` (`_do_batch`, `_winnow`).
- Added farmed-only species `emmer` and `barley` (`where: "farmed", density: 0`, swept by sickles with zero shattering) in `data/plants.json`, their 6 items in `data/items/domestication.json`, mill grinding in `data/survival.json`, animal feeds/baits in `data/animals.json`, and trade worths in `data/trade.json`.
- Added procedural pure-stdlib art generator `tools/items/domestication_art.py`, standalone part files `assets/models/voxel_items_domestication.json` and `assets/models/voxel_scenes_domestication.json` (merged by `scripts/entities/voxel_items.gd`), `data/textures/domestication.json`, provenance record `docs/release/provenance/2026-12-28-grain-domestication.md`, and guide page `data/guide/domestication.json`.
- Added `tests/smoke_domestication.gd` covering asset/model loading, shattering/yield math, multi-generation einkorn-to-emmer and barley-to-domestic-barley transitions, poor-plot hold, zero domestic shatter loss, and threshing/winnowing line preservation.

## Save format

Optional `"line"` field added to saved grain/ear stacks and crop entities (omitted when 0). World generation is unchanged (`emmer` and `barley` are `where: "farmed", density: 0`). Per `bump-save-version`, `SaveSystem.VERSION` is NOT bumped while this PR stays a draft waiting for Block's art review; it will be bumped from `origin/main` right before marking ready.
