# Questions 1630 to 1639: far grass thinning and the 128 m and longer grass distances

Nothing here waits on an answer; issue #1224 is closed.

Raised by thinning the far grass with distance and adding a 128 m Grass distance (asked for by Kyle, 2026-12-21: "what are things we can do to make the grass load farther but not tank performance"; branch `claude/project-thread-m7ehf8`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1630. **How strongly should far grass thin out?** Built: every distant tuft is drawn up to 40 m, then fewer with distance, down to a quarter of the stands at 128 m, each kept tuft wider so the meadow looks as full (`THIN_M`, `THIN_KEEP`, `THIN_WIDEN` in `TallGrassView`; previews `grass-distance/` in the project files).
      Options: (a) as built (recommended); (b) gentler, down to a half, which looks closer to the grass before and sends about a tenth more far tufts; (c) stronger, down to an eighth, with wider tufts that start to read as blobs.
      **Answered by Block (2026-12-21, on a card): (a), as built.**
1631. **Should the High preset draw grass to 128 m?** Block's answer to question 1274 made 92 m the High default; 128 m is built as a choice the player makes, and no preset uses it.
      Measured headless, 128 m sends 2% fewer grass draw calls and 4% more grass triangles than 92 m did before the thinning.
      Options: (a) High stays at 92 m until F10 runs on Block's and Kyle's cards show 128 m costs nothing (recommended); (b) High uses 128 m now.
      Changing it changes Block's decision, so it needs both.
      **Answered by Block (2026-12-21, on a card): (a), High stays at 92 m until F10 runs on Block's and Kyle's cards show 128 m costs nothing.**
1632. **Does 128 m cost frames on Kyle's card?** The counts above are of what is sent, taken without a graphics card.
      Owed: an F10 run on Kyle's PC (RX 5600 XT, 2560 x 1440, High) at 92 m and at 128 m (set Grass distance, wait for the far grass to come in, press F10; the report records the distance).
      The F10 settings sweep has no 128 m row: its 3 second settle is too short for the far grass to be found.
      Kyle's two High runs of 2026-12-21 (21:35 and 21:46 UTC, `docs/benchmarks/kyle/`) were both at 92 m and most likely already had the thinning, so they don't answer this: a 128 m run, and a 92 m run beside it on the same build, are still owed.
      They do show the grass costs the main thread little (0.8 to 0.9 ms a frame).
      Open.
      **Answered by Block (2026-12-24, on a card): (b), keep 128 m as it is.** The F10 run on Kyle's card is still owed and stays recorded here; the grass costs the main thread little so far (0.8 to 0.9 ms a frame).
1633. **Should the distant tufts thin further past 128 m?** Raised by the 160, 192 and 256 m Grass distance choices (asked for by Kyle, 2026-12-22, for fast cards; branch `claude/project-thread-veh9p1`).
      Built: past 128 m the share stays at the quarter it reaches there, so 256 m sends 26% more grass triangles than 92 m (measured headless, `docs/design/tall-grass.md`).
      Options: (a) as built, a quarter all the way out (recommended: a fast card has room, and the far meadow keeps its look); (b) thin on past 128 m, down to an eighth at 256 m, which sends about a third fewer of the far tufts but the kept ones are drawn wider and start to read as blobs.
      Open.
      **Answered by Block (2026-12-24, on a card): (a), keep a quarter all the way out.** As built; the far meadow keeps its look. Not built as a change.
1634. **What does 256 m cost on a fast card?** The counts are of what is sent, taken without a graphics card.
      Owed: an F10 run on a fast card (the friend's RTX 4070, `docs/benchmarks/coodyyy-pc/`, or Block's) at 92 m and at 256 m on a 300 m or longer view, waiting for the far grass to come in before pressing F10, and one on Kyle's RX 5600 XT to see whether 160 m suits it.
      The F10 settings sweep can't answer it: it only pulls the grass in (70, 46, 24 m), and its 3 second settle is too short for far grass to be found.
      Open.
      **Answered by Block (2026-12-24, on a card): (a), wait for the fast-card run before judging 256 m.** Not built; the owed run stays recorded here.
