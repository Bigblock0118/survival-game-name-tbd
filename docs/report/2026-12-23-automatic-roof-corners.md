# Automatic roof corners (2026-12-23)

Question 2102, chosen by Block and by Kyle on 2026-12-23: a covering beside two rows rising different ways becomes a hip or valley by itself, and a gable's overhang stays straight.

- `Roofs.pick_corner` is now asked on every covering laid beside a roof piece. A corner is picked when both rows are really there.
- The first corner at a hip's ridge end has only one row beside it, so it is picked when the hip's end slope runs down from it: the piece one slope step down along the end slope is a row rising toward it (`Roofs._hip_end_below`, using `Roofs.slope_step`, so 1:2 and 2:1 roofs work). A gable's overhang has no such row and stays straight. Block chose this on question 3540.
- Shift+C for corners (question 2108) is gone: the key, its feedback line, the `roof_corner` target key and its right-click hint.
- The field guide page for roofs says so.
- `tests/smoke_m5_roof_corners.gd`: a hip without any key where two rows meet, a straight piece with one row beside it, the ridge end straight without an end slope below and a corner with one, at every pitch, and the second corner after the first.
- Not changed: save format, data files, co-op (the target no longer carries `roof_corner`).
