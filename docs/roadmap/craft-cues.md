# Craft cues: showing how a craft starts (asked for by Block, 2026-12-28)

Part of the plan in `ROADMAP.md`.
Record decisions, status and partly built work for this part of the plan here.

**Asked for by Block (2026-12-28):** players should see how to start a craft, and what a half-finished piece needs next, without reading a guide.
Three parts were named: joining two parts in the hands should be discoverable, a ground piece that needs a part should show a faint outline of it, and shaping a hammerstone should have a live work spot on the rock.

**Decided by Block (2026-12-28, question 114402):** the faint part and the rock spot show only with Tip help on.
Block also OK'd how the three cues look, from the preview picture.

## Status

- **Already on main:** cobbles and knapping stones are one item (pull request 870), and a hard cobble is struck on rock in the hand with no list (pull request 1050).
- **First draft on main (pull request 1144):** the join cue, the faint part on a ground piece and the work spot on rock ([`q114400-craft-cues.md`](../questions/q114400-craft-cues.md)).
  Question 114401 (R takes the part) is as built on the coordinator session's pick, not Block's or Kyle's.
- **Partly built:** dragging one part onto another in the inventory, asked for by Block (2026-12-28), on branch `claude/project-thread-64t4ic` (pull request 1192).
  How it behaves (one part to each hand, the screen closes, right click still splits) is the coordinator session's pick, not Block's or Kyle's (question 119201, [`q119200-drag-to-join.md`](../questions/q119200-drag-to-join.md)).
  Next step: tests and a picture, then Block's OK to merge.
