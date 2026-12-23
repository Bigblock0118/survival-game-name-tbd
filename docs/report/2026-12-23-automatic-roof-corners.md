# Automatic roof corners (2026-12-23)

Question 2102, chosen by Block and by Kyle on 2026-12-23: a covering beside two rows rising different ways becomes a hip or valley by itself, and a gable's overhang stays straight.

- `Roofs.pick_corner` is now asked on every covering laid beside a roof piece, not only when C or Shift+C asked for a corner. A corner is picked only when both rows are really there, so a piece with one row beside it stays straight.
- The first corner at a hip's ridge end has only one row beside it (the other row runs on past the empty block where the second corner goes), so it is still made only on Shift+C (`ridge_end` argument). Whether to keep that key is question 3540 (`docs/questions/q3540-automatic-roof-corners.md`).
- The field guide page for roofs, the right-click line (`CKeyHints`) and the Shift+C feedback line say so.
- `tests/smoke_m5_roof_corners.gd`: where two rows meet a covering is a hip without Shift+C; with one row beside it, it stays straight; at a hip's ridge end the first piece stays straight until Shift+C.
- Not changed: save format, data files, co-op (the target still sends `roof_corner`).
