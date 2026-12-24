# Questions 83600 to 83603

Raised while fixing the gaps a new player hits (asked for by Block, 2026-12-24: "Make fixes for these issues", about the ranked gaps list from Grok's path walks, kept in the agents' vault).
The fixes with a sure cause (wrong or missing text, hint lines) are built in the same pull request; these are the gaps that need a choice first.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

83600. **Something that starts fishing:** trout are in every stream from the first day, but no hint, goal or thought sends a new player to them.
     The first-day page now names a wooden spear for trout and the drying rack, and carrying raw fish shows a drying line.
     Options: (a) **leave it at that text**; (b) a goal under Tab ("Catch a fish") after the fire; (c) an inspect thought on a swimming fish (fish are animals, which thoughts don't cover yet, so it needs a small code change).
     Recommended: (a) until a playtest shows players miss fish.

83601. **A winter house:** the hints and goals stop at the first closed room, and any Shelter finishes the goal, a bare wattle hut too, which won't hold midwinter nights.
     The rooms page now has a "house for winter" paragraph, and the Surroundings line for Solid shelter names daub, cob and packed logs.
     Options: (a) **a goal under Tab, "Build a Solid shelter", after the first closed room**; (b) a tips-box line in autumn while the player has only a Shelter; (c) both; (d) leave it to the guide.
     Recommended: (a), since it uses the shelter class the game already works out and needs no season check.

83602. **Wild grain out of season:** wild einkorn and barley give ears in any month, while the guide says to pick ripe (golden) stands.
     Options: (a) **ears only when ripe** (months 5 to 8; a new world's first ripe month is about 39 game days in, so bread comes much later); (b) keep ears all year and change the guide's words.
     Recommended: (b) until the bread playtest (question 2257 keeps the farming numbers until then).

83603. **Hammerstone and flake "likely" craft:** on bare ground the right-click line of a held hammerstone or sharp flake may name a craft that uses up the player's only knapping tool or blade (a stone map, a spear point).
     Options: (a) **leave out recipes that use up the held tool from "likely"**; (b) keep it as built.
     Recommended: (a), after a quick run shows which craft it names.
