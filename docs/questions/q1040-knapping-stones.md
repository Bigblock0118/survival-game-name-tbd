# Questions 1040 to 1049

Raised by more knappable stones and volcanic fields (asked for by Block, 2026-12-20: "more stones should be nappable beyond chert" and "nappable stones should be larger"; Block chose flint, quartzite, vein quartz and volcanic rock with basalt and obsidian).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1040. **What obsidian is best for:** built from its traits alone: the sharpest break (fracture 100) but brittle and quick to dull (toughness 10, edge retention 30), so an obsidian flake or knife reaches the same quality as chert and wears out in about half the uses.
      Options: (a) **as built** (recommended: realistic, and flint stays the all-round best); (b) obsidian edges also cut faster (butchery, hide scraping, cutting cord); (c) obsidian only for small points and blades, not hand axes or axe heads.
     **Answered by Block (2026-12-21): (b), obsidian edges also cut faster (butchery, hide scraping, cutting cord), on top of the build from its traits.** Built on branch `claude/project-thread-ei7t0d`: `cut_speed` 1.25 on obsidian in `data/materials.json`, applied to butchery swings and to carving and scraping work (`ToolDefs.cut_speed`; the number is question 1400).
1041. **Which stones strike sparks from pyrite:** built as now: any carried flake, knapping stone or hand axe strikes sparks, whatever its stone.
      Options: (a) **only flint, chert, quartzite and quartz** (recommended: basalt and obsidian don't strike useful sparks); (b) every stone, as built.
     **Answered by Block (2026-12-21): (a), only flint, chert, quartzite and quartz strike useful sparks from pyrite; basalt and obsidian don't.** Built on branch `claude/project-thread-ei7t0d`: the pyrite's `spark.stones` list (`Sparks.strikes_sparks`).
1042. **Hammerstones from the new rock:** built as now: hammerstones are still limestone or granite cobbles from the banks.
      Options: (a) **basalt and quartzite cobbles also serve as hammerstones** (recommended: they are the classic hard hammers); (b) leave hammerstones as they are.
     **Answered by Block (2026-12-21): (a), basalt and quartzite cobbles also serve as hammerstones.** Built on branch `claude/project-thread-ei7t0d`: the striking-stone role already took any stone, so what changed is that bank and ford cobbles now come up as quartzite and, on a volcanic field, basalt (`GenPlacement.cobble_stone`; question 1401).
1043. **How often volcanic fields come:** built as one in the first map (in one of the three regions away from the start, never the start's own) and in about three regions out of ten past it, each 70 to 120 m across.
      Options: (a) **as built** (recommended); (b) rarer past the first map (one in ten), so obsidian stays a trading-distance find; (c) more often.
     **Answered by Block (2026-12-21): (a), keep volcanic field frequency as built.**
1044. **Large stones drawn larger on the ground:** the knapping stones are 20 cm now, so `GroundLook` still draws them about half again larger than life on the ground (as large as a 30 cm stone).
      Options: (a) **leave it** (recommended: they read well from a few metres); (b) draw stones of 20 cm and more life size.
     **Answered by Block (2026-12-21): (a), leave it: knapping stones stay drawn about half again larger than life on the ground.**
