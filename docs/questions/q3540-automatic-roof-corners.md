# Questions 3540 to 3549

Raised while building automatic roof corners (Block and Kyle, question 2102, 2026-12-23; branch `claude/project-thread-lrl53y`).
See "Open questions" in `ROADMAP.md` for the rules.
The design is in `docs/design/beams-and-roofs.md`.

3540. **The first piece at a hip's ridge end:** a covering laid where two roof rows really meet becomes a hip or valley by itself, and a gable's overhang stays straight because only one row is beside it.
      The first corner at the end of a hip's ridge also has only one row beside it, so it looks like a gable's overhang to the pieces beside it.
      Options: (a) Shift+C stays for that one piece; (b) the corner comes by itself when the hip's end slope runs down from the piece, which a gable's overhang lacks; (c) lay the second corner first and the first comes from it.
      **Answered by Block (2026-12-23, on a card in another thread): (b), "Corner when the hip end is below".** At the top of a roof a corner forms by itself if the hip end's row sits one level down; a gable's overhang has no such row, so it stays straight.
      Built in pull request 642: the row below is found one slope step down along the end slope (`Roofs.slope_step`, `Roofs._hip_end_below`), so 1:2 and 2:1 roofs close the same way; Shift+C for corners is gone.
