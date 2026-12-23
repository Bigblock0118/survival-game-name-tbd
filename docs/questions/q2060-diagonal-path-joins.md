# Questions 2060 to 2069

Raised by Block's check of the diagonal paths (2026-12-22, thread "Check diagonal path problems"; `docs/report/2026-12-22-diagonal-path-joins.md`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2060. **Fix one-block-wide diagonal paths that break into patches?** A path one block wide whose tops meet only at their corners (every diagonal stretch of a generated game trail, which steps in eight directions) drew as separate patches touching at points: the frayed edge can't reach across a joint where two blocks only touch at a corner.
      Options: (a) **join the corners in the block shader** (recommended: fixes every such line, walked or generated, with no change to saves or trail layout); (b) lay game trails as staircases (four directions only), so diagonals come out two blocks a step like a player's path; (c) leave them.
      **Answered (a) by Block, 2026-12-22, on a card.** Built on branch `claude/project-thread-ga6uoq`: the path runs on across such a corner in a band 0.42 m either side of the line between the two tops (`BRIDGE_HW` in `blocks.gdshader`); previews in `diagonal-paths/` in the project files; Block approved the look from them (2026-12-22).
2061. **Round the inside corners of bends and staircases too?** The corner joint only fills a corner where the top across it is the other ground (a one-wide diagonal); the notch on the inside of an L-bend or of a staircase path, where the top across the corner is the path too, stays square as before.
      Options: (a) **leave inside corners as they are** (recommended: a staircase already reads as one band in the previews, and rounding notches needs the path tops beside them to agree on a curved edge too); (b) round them as well, so bends cut the corner a little the way people walk.
      **Answered by Block (2026-12-22, on a card): (b), round inside corners of bends and staircases too.** Built on branch `claude/project-thread-ga6uoq`: the path cuts across an inside corner by `BEND_CUT` (0.55 m from the corner along its diagonal, in `blocks.gdshader`), so a staircase reads as a diagonal band; previews `inside_corners_before_after_v1.png` in `diagonal-paths/` in the project files.
2062. **Width of the band across a corner joint:** built at 0.42 m either side of the line between the two tops (about 0.84 m across, a little narrower than the blocks it joins, which are 1.4 m across their corners).
      Options: (a) **as built** (recommended); (b) narrower (0.3 m), so the joint still pinches a little; (c) wider (0.5 m).
      **Answered by Block (2026-12-22, on a card): (a), as built (0.42 m either side).**
