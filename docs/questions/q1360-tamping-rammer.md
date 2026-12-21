# Questions 1360 to 1369

Raised by the tamping rammer (asked for by Block, 2026-12-21, answering question 1144 with "keep what tamps now, and work on a purpose-built rammer"; design in `docs/design/early-building.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1360. **Rammer numbers:** built so each swing adds 0.6 (a pole adds 0.25, raw timber 0.35) and takes 1.0 s: loose dirt packs in 2 swings, loose clay and gravel in 3.
      Options: (a) **keep these** (recommended: about twice as fast as raw timber, and the foot has to be made first); (b) faster still, one or two swings a cell; (c) closer to raw timber, so it is only a little quicker.
     **Answered by Block (2026-12-21): (b) faster still: the rammer packs a cell in one or two swings.**
      Built (branch `claude/project-thread-7xq8n4`): each swing adds 1.0, so loose dirt packs in 1 swing and loose clay or gravel in 2 (before: 2 and 3).
1361. **Rammer weight:** built at 5 kg, a heavy stock you notice in the pack.
      Options: (a) **keep 5 kg** (recommended); (b) lighter, about 3 kg; (c) heavier, about 8 kg, with a slower swing.
     **Answered by Block (2026-12-21): (a) keep 5 kg.**
1362. **Wear:** a rammer never wears out, like a pole or raw timber used for tamping.
      Options: (a) **no wear** (recommended: it only presses earth); (b) wear slowly with use, and need new lashings or a new foot after many hundreds of cells.
     **Answered by Block (2026-12-21): (a) no wear: the rammer only presses earth.**
1363. **Handles:** drawn and made with two stick handles lashed across a neck (1 raw timber, 2 sticks, 2 cordage).
      Options: (a) **keep** (recommended); (b) a single T-bar handle; (c) no cordage, with the handles pegged through the neck.
     **Answered by Block (2026-12-21): (a) keep two lashed stick handles.**
1364. **A wider foot:** a swing packs the one 0.5 m cell aimed at, as every tamper does.
      Options: (a) **one cell** (recommended: keeps tamping simple); (b) a swing also packs the cells beside it in the same row; (c) a swing packs a 2 by 2 patch of cells.
     **Answered by Block (2026-12-21): (c) a 2 by 2 patch: a rammer swing packs a 2 by 2 patch of cells.**
      Built (same branch): `patch` 2 in the rammer's `tamp` entry; a swing packs the aimed cell and its three neighbours on the same level that are loose dirt, clay or gravel, toward where the look line hit the cell (into the block when a side face was hit); the aim outline shows the patch, and poles, raw timber, posts and wall logs stay one cell.
