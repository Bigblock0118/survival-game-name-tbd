# Questions 440 to 448

Moved here from the "Open questions" section of `ROADMAP.md` on 2026-12-18 (asked for by Block), so parallel pull requests stop editing the same lines. Answered questions stay, marked answered, so their numbers are never reused. See "Open questions" in `ROADMAP.md` for the rules.

Raised by the pottery, charcoal and stone answers (2026-12-18; all answered by Block the same day):

440. **The burnishing stone:** answered by Block (2026-12-18): **keep the hammerstone** for the fine burnish (as built).
441. **What a hearth does:** answered by Block (2026-12-18): **it also counts extra toward a closed room's warmth**, besides keeping its embers 1.5 times as long.
     Built (first draft, branch `claude/project-thread-c6touw`): a fire with `hearth` counts `hearth_boost` (1.3) times in `Shelters.fire_c` (data/survival.json "shelter").
442. **Shale paving:** answered by Block (2026-12-18): **it raises a room's insulation.** Built (first draft, branch `claude/project-thread-c6touw`): `Shelters.room_at` adds up to `paving_bonus` (0.1) to a room's insulation by the share of its floor paved (room `paved`).
443. **Firing heat thresholds:** answered by Block (2026-12-18): **softwoods pass, so seasoned spruce alone fires pots hard.** Built (first draft, branch `claude/project-thread-c6touw`): data/fire.json pottery heat `soft_below` 0.6 and `hard_from` 0.75, so any seasoned wood fires hard (spruce 0.76) and only green, damp or rotten wood fires soft; part-seasoned wood in between fires normally.
444. **Carried greenware in water:** answered by Block (2026-12-18): **yes, when you wade or swim deep enough to soak you.** Built (first draft, branch `claude/project-thread-c6touw`): `Pottery.slump_carried` (from `dry_carried`) turns carried greenware back into clay when the water at your feet is at least `carried_soak_m` (1 m) deep.
445. **Lids beyond the pot:** answered by Block (2026-12-18): **a lid also closes a water or storage jar, sealing it like pitch** (slower spoiling, keeps mead from souring).
     Built (first draft, branch `claude/project-thread-c6touw`): the pot lid's `closes` list; right-clicked onto a placed storage jar, or with a water jar carried (`Pottery.close_jar`), it sets the jar's `sealed` and keeps the lid on the stack (`lid`; the placed jar draws it).
     Souring is built on branch `claude/project-thread-yr8xip` (`Souring`): mead and birch wine left in an open-mouthed container sour into vinegar, and a lid on the jar keeps them (Block chose lids and stoppered skins, question 610).
446. **Clay lamp numbers:** answered by Block (2026-12-18): **fine as built.**
447. **Whorls and loom weights before cloth:** answered by Block (2026-12-18): **hold the recipes until spinning and weaving (question 332) exist.** Built (first draft, branch `claude/project-thread-c6touw`): the `unfired_whorl` and `unfired_loom_weight` recipes are taken out of data/recipes.json (in git history at commit 7610e9c, to put back with question 332); the items, their firing, models and icons stay.
     Put back with spinning and weaving (branch `claude/project-thread-ojkr31`).
448. **Box look for the older pottery and other items:** answered by Block (2026-12-18): **redo them in the box look with voxel icons.** Built (first draft, branch `claude/project-thread-c6touw`): the clay pot, bowl and storage jar are box models (`PotModels.BOXES`) everywhere they are drawn (ground, firing pit, fire, the placed jar with a square bark or clay lid), and the pot, bowl, jar, potsherd and grog icons (unfired and fired) come from `pottery_icons_voxel.py` like the question 244 pieces.
     Other items outside pottery keep their art.
