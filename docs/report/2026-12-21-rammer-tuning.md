# Rammer speed and patch size (2026-12-21)

Asked for by Block (2026-12-21, answering questions 1360 to 1364 on cards).
Branch `claude/project-thread-7xq8n4`.

- Speed (Q1360): the rammer's `tamp` power went from 0.6 to 1.0 a swing, so loose dirt packs in 1 swing and loose clay and gravel in 2 (before: 2 and 3).
- Patch (Q1364): `tamp.patch` 2 makes a swing pack a 2 by 2 patch of loose cells, the aimed one and its three neighbours on the same level, for one swing's cost (`Tamping.patch`, `Tamping.tamp` takes the swing's target).
  The host picks the neighbours toward where the look line hit the cell, so co-op needs no change.
  The aim outline draws all the cells the swing will pack; poles, raw timber, posts and wall logs stay one cell.
- Kept as built (Q1361 to 1363): 5 kg, no wear, two lashed handles.
- `GameData` refuses a `patch` other than 1 or 2.
- Guide: the Tamping paragraph of "First shelters" mentions the patch.
- Tests: `tests/smoke_early_building.gd` (`_rammer`): swing counts, patch cells for both sides of a cell, a whole patch packed in one swing, a non-loose neighbour left out, a pole still one cell.
