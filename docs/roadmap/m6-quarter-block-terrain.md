# Quarter-block terrain (Block's playtest notes 2026-12-17, priority 6; branch `claude/project-thread-q81tpm`)

Part of the plan in `ROADMAP.md`, moved into its own file on 2026-12-18 (asked for by Block) so parallel pull requests stop editing the same lines. Record decisions, status and partly built work for this part of the plan here.

Block asked for smoother natural ground than whole 1 m steps.
Offered 0.5 m steps (half-height blocks), 0.25 m layers, or 0.25 m cells everywhere, **Block chose half-metre steps** (2026-12-17).

- **Built (first draft):** six half-height ground blocks in `data/blocks.json` (`grass_half`, `dirt_half`, `sand_half`, `gravel_half`, `clay_half`, `packed_earth_half`; key `half_of`), kept within the first 64 states so the generator writes them as raw bytes.
  A half block is one byte like a full block, so the generated world costs no extra memory or save space (about 45% of dry ground tops out on one).
  `VoxelWorld.get_block` reads it as SUBDIV and `get_micro` / `get_cells` give its lower 4 cells as its full block and its upper 4 as air, so collision, aiming, digging, rooms and support all treat it as a dug-down block; the first dig turns it into real cells.
  `get_block_raw` gives the stored state, `ground_block` the full block it is made of, `is_half_block` tells, and `set_ground` changes the ground type while keeping the height (half state, or lower cells when the new block has no half form).
  `set_block` refuses SUBDIV.
- **Generator:** dry soil keeps its height to the nearest 0.5 m (`WorldGenerator._column_data` keeps the half-height state of each column's top block in the column data, `fill_column` writes it and `gen_block` returns it, so placement sees it without filling chunks); bare rock, river and pond beds and gravel bars keep 1 m steps.
  Trees, scatter, plants and deadfall stand on the real top (`_top_of`); boulders replace a half block under them.
- **Drawing:** the mesher draws a half block as one 1 m top quad half a block up and 0.5 m side quads; the sides pass UV.y = 0.5 so `blocks.gdshader` shifts the side texture up and the grass edge shows.
- **Systems that read the ground:** tall grass grows on half grass from its real top (`TallGrass.stand_base`); trails wear and pack half blocks into their half forms (a half sand block takes no tracks); grass creeping back and plant spread read `ground_block`; camps level a half block under a lean-to piece; the spawn search takes half grass.
- **Tilling a half block** heaps it into a whole tilled block (a raised bed). Question 190.
- **Building on half ground:** first built as: placed pieces need a whole block, cells filled to the top or a post under them, so a half block must be filled up (place cells on it) or dug down first (question 191).
  **Changed by Block (2026-12-20):** "all blocks and building pieces should be placable on half blocks where it logically makes sense"; he chose "pieces reach down, blocks set in" (posts and walls reach 0.5 m down to the step, beds and slabs lie on it, whole blocks are set into it, tops stay on the grid) and asked that doors keep their 2 m over a threshold you walk over.
  **Built (first draft, branch `claude/project-thread-skanwj`):** `HalfSteps`, design in `docs/design/half-steps.md`, open questions 1260 to 1263.
- Smoke checks in `tests/smoke_quarter_terrain.gd`. Save version 24.
- Coordination: the world generation phase 2 thread owns column data, regions, water and streaming; this work owns cell storage, the mesher and the top-block rule in `_column_data`.
