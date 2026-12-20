# Questions 920 to 929

Raised by the water edges work (asked for by Block, 2026-12-19: gaps in waterfalls, water into partial blocks, banks tapered with half blocks).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

920. **A shallow shelf under the water at the bank:** built so the bank steps down to the water on a half block just over it, and the water is still at least 1 m deep right up to the bank.
     Options: (a) keep it; (b) also make the outermost ring of a river, stream or pond 0.5 m deep (a half block on the bed with water over it), so the bank tapers under the water too (more systems read the water's depth at its edge, so it needs a wider check); (c) (b) on ponds and lakes only, where the water is still.
     Recommended: (b), after a look in game at the half-block banks.
     **Answered by Block (2026-12-20): (b), the outermost ring of every river, stream and pond is 0.5 m deep, so the bank tapers under the water too.**
     Built 2026-12-20 (first draft, branch `claude/project-thread-1630hu`): `WorldGenerator.SHALLOW_RING`, lakes and fords too; save version 40.
921. **A fall over a slanting lip:** built so where a river runs at a slant to the grid, its waterfall's sheet steps a block at a time across the lip (blocky, like the rest of the world), with the sheet's back faint from above.
     Options: (a) keep it; (b) draw the sheet as one smooth slanted face (not blocky); (c) keep it blocky and square the fall's lip to the grid where the river is near a slant.
     Recommended: (a), in keeping with the blocky style (Block, 2026-12-18: all models and textures blocky).
     **Answered by Block (2026-12-20): (b), draw the sheet over a slanting lip as one smooth slanted face, not blocky.**
     Built 2026-12-20 (first draft, branch `claude/project-thread-1630hu`): `FallSheet`.
