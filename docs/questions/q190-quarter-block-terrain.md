# Questions 190 to 192

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by quarter-block terrain:

190. **Tilling a half-height block:** answered by Block (2026-12-18): **refuse until it is levelled:** tilling a half-height block is refused until the player fills it up or digs it down.
     Changes the first draft (which heaps it into a whole tilled block).
     **Built (same branch):** `Farming.till` refuses a half-height block ("fill it up or dig it down to level it first").
191. **Building on half-height ground:** answered by Block (2026-12-18): **keep it:** levelling is part of building, so pieces still need a whole block (or cells filled to its top, or a post) under them.
     **Changed by Block (2026-12-20):** pieces and blocks go on half steps where it makes sense: he chose "pieces reach down, blocks set in", and doors keep their 2 m over a walkable threshold (`docs/design/half-steps.md`, questions 1260 to 1263).
192. **Rock and water beds keep 1 m steps:** answered by Block (2026-12-18): **both get half steps** (answered in words): rock (granite, limestone, chert and the rest) and the shore, river and pond beds get half-height steps too, without waiting for the geology step.
     **Built (first draft, same branch):** new half states for granite, limestone, chert, sandstone, shale and copper ore, and `sand_bed_half`, `gravel_bed_half`, `clay_bed_half` whose upper half is water (`half_top` in data/blocks.json); bare rock rounds to 0.5 m like soil (column marker `ROCK_HALF`, the rock from Geology) and river, stream and pond beds deepen smoothly in 0.5 m steps (1 to 3 m).
     Save VERSION 32.
