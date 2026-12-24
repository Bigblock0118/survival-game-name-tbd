# Questions 1190 to 1199

Raised by spreading tall grass over its block with varied heights (asked for by Block, 2026-12-20: "Tall grass needs to spread more across a block not be so tightly grouped, heights and density should vary to avoid looking copy and pasted").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.
These were raised on `claude/project-thread-vdv4n4` (pull request 327), which was not merged: Block found its results poor and the work was done again as scattered tufts (`GrassTufts`, questions 1270 to 1273 in `q1270-grass-tufts.md`).
The numbers are kept here so they aren't reused.

1190. **How should a clump spread over its block?** Withdrawn (2026-12-20): it asked about the `clump_spread` settings of pull request 327, which was replaced. Question 1272 asks the same of the tufts.
1191. **How much should stand heights vary?** Withdrawn (2026-12-20) with pull request 327. Heights now swing by 0.16 in patches 9 m wide and by 0.2 per tuft, and thin grass is shorter (`height_swing`, `height_jitter`, `thin_height`); raise it again if they should differ more or less.
1192. **How much should clump shapes and seed heads mix?** Withdrawn (2026-12-20) with pull request 327; the tufts leave the patches of each grass kind as they were.
1193. **May grass stand off its block's middle?** Question 461 (Kyle's choice, agreed by Block, 2026-12-18) made every stand one full-size clump centred on its block.
      Block (2026-12-20) found that placement "too uniform", one clump per block reading as a grid, so a stand is now drawn as one to three tufts scattered over its block (`GrassTufts`); a stand still fills its block and every tuft's foot stays on it, but nothing stands in the exact middle any more.
      This changes how a decision Kyle made looks, so it needs Kyle too.
      Options: (a) keep the scattered tufts (Block's direction, recommended: the grid is gone and it draws less than before); (b) one whole centred clump again (`tufts` 1 on every model, `seeded_tufts` 1, `seeded_every` 1), keeping only the varied heights; (c) tufts kept nearer the middle (a larger `edge_m`), halfway between the two.


**Answered by Block (2026-12-24, on a card): (a), keep the scattered tufts.** This changes Kyle's question 461, so it stands only once Kyle agrees; until then the built grass stays as it is. Not built as a change of its own.