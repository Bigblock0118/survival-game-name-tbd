# Questions 1400 to 1409

Raised by building Block's 2026-12-21 answers on pole uprights, chinked dry stone, double doors, path edges and trail textures, and the knapping stone numbers (questions 1040 to 1042, 1143, 1145, 1221, 1223, 1280).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1400. **How much faster obsidian cuts:** built at 1.25 times (`cut_speed` on obsidian in `data/materials.json`) for butchery, hide scraping and carving (cutting cord included), on top of its other traits; knapping and hewing are not changed.
      Options: (a) **1.25** (recommended: a clear gain without making flint and chert pointless); (b) 1.5, a big gain; (c) 1.1, a small one.
      **Answered by Block (2026-12-21, on a card): (a), 1.25 times, as built.**
1401. **How many hammerstone cobbles are basalt or quartzite:** built so about one in eight of the bank and ford cobbles that were granite is quartzite, and on a volcanic field half of all cobbles are basalt; the number of cobbles is unchanged.
      Options: (a) **as built** (recommended); (b) more quartzite and basalt, so they are as common as granite; (c) only on volcanic fields (basalt) and in quartzite country.
      **Answered by Block (2026-12-21, on a card): (a), as built.**
1402. **What a pole upright carries, exactly:** built so a hewn beam run can't rest on one (`Beams.why_not` says so), sod can't be laid on a roof run that rests on one (checked when the sod goes on, not afterwards), and everything else rests on it as before: wall panels, doors, rafter poles with boughs, thatch or bark.
      Options: (a) **as built** (recommended: the rule stops at placing, so an old roof isn't pulled down); (b) also bring a sod roof down when its last wooden post is swapped for a pole upright; (c) a pole upright also can't carry a rafter run longer than a short span.
      **Answered by Block (2026-12-21, on a card): (a), as built.**
1403. **What chinks dry stone:** built so 1 sphagnum moss or 1 daub (clay worked with chopped grass, the same as for a log wall) pressed into one 0.5 m cell makes chinked dry stone, one block per rock, insulation 0.65 (0.6 for obsidian) against 0.4; raw clay on its own is still set down as loose clay.
      Options: (a) **moss or daub** (recommended); (b) raw clay too, which would take the place of setting clay against a stone wall; (c) a separate block for moss and one for clay, with different looks.
      **Answered by Block (2026-12-21, on a card): (c), a separate block for moss-chinked stone and one for clay-chinked stone, with different looks.** Built (2026-12-21, previews approved by Block): `moss_packed_dry_stone_<rock>` (from 1 sphagnum) and `clay_packed_dry_stone_<rock>` (from 1 daub), each with its own texture; the numbers (1 moss or 1 daub a cell, insulation 0.65 against 0.4) stay as built.
      Block asked on 2026-12-21 that "chinked" be dropped as it resembles a slur, and chose "packed", so the new blocks are called packed; the first version's `chinked_dry_stone_<rock>` saves load as moss-packed (`BlockRegistry.id_of_saved`).
1404. **How a path's texture turns:** built so a trodden, trail or packed top on a path that runs along z (more of its worn neighbours north and south than east and west) turns its texture a quarter; a bend, a junction and a path two blocks wide keep the texture as drawn, and diagonal paths take the nearer axis.
      Options: (a) **as built** (recommended: the question's own "accept seams at bends"); (b) also turn by 45 degrees for diagonal paths, which needs a texture that tiles at 45 degrees; (c) make bends smoother by turning the corner block halfway.
      **Answered by Block (2026-12-21, on a card): (b), also turn the texture by 45 degrees for diagonal paths.** Built (2026-12-21, previews approved by Block): each worn stage has a diagonal drawing that tiles at 45 degrees (`tools/ground/trail_textures.py` with `ANGLE=45`, `assets/textures/entities/*_diag.png`), and the mesher marks a top on a diagonal path (`ChunkMesher._edge_code`); the rule is question 1770.
