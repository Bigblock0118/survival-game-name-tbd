# Copper nails, wire and strap hinges in place of cordage (2026-12-22)

Asked for by Block (question 1905, on a card: (a) stand in for cordage, a little better).

- A stage alternative (`alt`) can now carry a `bonus` modifier, applied when that alternative is used (`Workpieces.stage_variant`; validated in `GameData`).
- Plank door and plank shutter: nails and strap hinges together (1.08), nails with cordage hinge loops (1.05), or cordage lashing on strap hinges (1.04).
- Plank box: 16 nails instead of 4 cordage (1.06).
- Hafted stone axe, ground axe, stone adze, stone knife, stone-tipped spear, and the copper axe, knife, hoe, pick and adze: a coil of copper wire binds the head instead of cordage (1.06).
- A copper bar now makes six coils of wire (80 g each), so a coil suits one binding; the riveted pot's bail still takes one.
- Field guide notes for nails, wire and strap hinges; item notes in `data/items.json`.
- Tests: `_stand_ins` in `tests/smoke_copper_stock.gd` (the door's choice, wire on tool recipes, a nailed box better than a lashed one, nails used and cordage kept).
