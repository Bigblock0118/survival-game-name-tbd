# Questions 1630 to 1639: far grass thinning and the 128 m grass distance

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

1550. **CI test only, not a real question.**
