# Questions 3130 to 3139: best materials for each tool

Raised by the first draft of the best materials display (`docs/design/material-advice.md`, asked for by Block, 2026-12-23: "we need clearer indication of which material work best for which tools").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3130. **Should quartzite and basalt make the best axe and adze heads?**
      The plan and the code disagree here.
      The field guide's "Knapping stones" page and the note in `data/materials.json` say quartzite makes "good choppers and axes" and basalt "sturdy axe and adze heads".
      But every stone head is scored by the one `cutting_edge` role (fracture and hardness), so on main basalt scores 60 and quartzite 71 against flint's 93 for an axe head, and both edges also wear faster than chert's (71% and 89%).
      Now that the scores are shown to players, the guide text and the numbers say opposite things.
      Options:
      (a) Axe, adze and hand axe heads get their own role that counts toughness (and a wear factor that counts it too), so quartzite and basalt rank best for them and flint and chert stay best for blades (recommended: it makes the choice of stone matter, and matches what the guide already says).
      (b) Keep one edge score: flint and chert are best for every edge, axes included, and the guide's text about basalt and quartzite axes is changed to match.
      **Answered (a) by Block, 2026-12-23:** chopping heads count toughness.
      Built: a `chopping_edge` role (toughness 0.45, hardness 0.3, fracture 0.25) for axe, adze and hand axe heads, and a wear that weighs edge retention and toughness evenly against chert's (`wear`, `wear_ref`).
      **Answered by Block (2026-12-23): (a), axe, adze and hand axe heads get their own role that counts toughness (and a wear factor that counts it too), so quartzite and basalt rank best for them; flint and chert stay best for blades.** Not built yet: as built, every stone head is still scored by the one `cutting_edge` role.
3131. **Should the crosshair box say what a wood or stone is best for?**
      The first draft shows the rankings in the field guide, the inventory details and the knapping and carving list, but not in the crosshair box.
      Options:
      (a) Yes, one short line when you look at a tree or a loose stone ("Yew: the best wood for bows and hafts"), so you can choose before you fell or pick up (recommended: felling is where the wood choice is made).
      (b) No, keep the crosshair box short; the details and the guide carry it.
      **Answered (a) by Block, 2026-12-23:** one short line; built (`MaterialAdvice.tree_line`, `stock_line`).
