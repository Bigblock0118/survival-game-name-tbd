# Questions 1900 to 1909: the trip hammer

Raised while building the trip hammer (Block, question 1473: mill power drives a trip hammer; Block, 2026-12-22, on a card: it both crushes ore and hammers copper); design `docs/design/mechanical-power.md`, branch `claude/project-thread-roeg1z`.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1900. **What should the trip hammer do, since the stamp mill already crushes ore?**
      Options: (a) hammer copper; (b) crush ore; (c) both.
      **Answered by Block (2026-12-22, on a card): (c) both.**
      Built: it crushes what the crushing stone and stamp mill crush (`crushes_into`), and re-edges a worn copper tool put on its anvil as the tool's hand re-edge does (question 1901).
1901. **What should "hammering copper" under the trip hammer make?** Built: it re-edges worn copper tools (each tool's `reedge_` recipe: durability back, the copper hammered harder by the hand re-edge's blows, brittle past the hand's limit until annealed), with no new items.
      Options: (a) **re-edging only, as built** (recommended for now: it uses the copper tools that already exist); (b) also draw copper ingots out into new sheet and bar items for later recipes (new items and art); (c) also do the hammer steps of copper recipes, such as the saw blade, at the hammer.
      **Answered by Block (2026-12-22, in a thread: "q1901 a b and c"): all three.** Built: (a) re-edging. Built on branch `claude/project-thread-roeg1z` (2026-12-22): (b) an ingot under the hammer is drawn into a `copper_bar`, a bar put back is beaten into a `copper_sheet` (Block, on a card: "Ingot to bar, bar to sheet"; look approved from `previews/power/copper_bar_sheet_v1.png`: "go ahead with those"); their uses are question 1904.
      Built on the same branch: (c) a cast copper head (axe, adze, pick, hoe, knife, chisel, tong jaws) comes back with its recipe's opening hammer stage done, and finishing it by hand starts past it; preview `previews/power/trip_hammer_steps_v1.png`.
      Earlier note, now built: (c) the hammer steps of copper recipes done at the trip hammer; both need new items and art, with previews first.
1902. **Should the trip hammer harden copper past what hand hammering can?** Built: no, it hammers the same blows as a hand re-edge, so the same annealing rules hold.
      Options: (a) **the same as by hand, as built** (recommended); (b) more blows each time, so tools need annealing more often; (c) the machine anneals between blows too, so tools never grow brittle under it.
      **Answered by Block (2026-12-22, on a card): (a) the same as by hand, as built.**
1903. **How much power and work should the trip hammer take?** Built: 20 W to 1 kW, 12 kJ a kilogram for crushing (a little faster than the stamp mill's 15), and 30 kJ to re-edge one tool.
      Options: (a) **as built** (recommended until a playtest); (b) other numbers.
      **Answered by Block (2026-12-22, on a card): (a) as built.**
1904. **What should copper bar and copper sheet be used for?** Built: nothing yet beyond melting down again in a crucible like an ingot (Block, question 1901 (b): "for later recipes").
      Options: (a) **bar for drawn pieces (awls, fishhooks, nails, rivets, wire) and sheet for riveted vessels (a copper cauldron or pot) and copper fittings such as hinge straps, each a new recipe with art** (recommended: the uses smiths made of them); (b) bar and sheet stand in for ingots in existing copper recipes; (c) leave them as stock until bronze and iron.
      **Answered by Block (2026-12-22, on a card): (a) drawn pieces and riveted vessels.** Built on branch `claude/project-thread-roeg1z`: from a bar, `copper_nails` (40), `copper_rivets` (100), `copper_wire` (a coil), 12 awls or 24 fishhooks; from a sheet, `copper_hinge_straps` (a pair), and with a second sheet, 30 rivets and a wire, the `copper_pot` (4 litres, fireproof, never leaks or cracks); preview `previews/power/copper_from_stock_v1.png`; what nails, wire and hinges do is question 1905.
1905. **What should copper nails, wire and strap hinges do once made?** Built: the riveted pot's bail takes a wire; otherwise they are stock.
      Options: (a) **stand in for cordage, a little better: nails for the lashing on plank doors and boxes, wire for binding tool heads, hinges for a door's hinge loops, each raising quality a little** (recommended: the stage "alt" swaps the game already has); (b) the same swaps, making the piece last longer instead; (c) make them now, uses later.
      **Answered by Block (2026-12-22, on a card): (a) stand in for cordage, a little better.** Built on branch `claude/project-thread-roeg1z`: stage alternatives (`alt` with a `bonus` modifier, `Workpieces.stage_variant`): nails and strap hinges on plank doors and shutters (1.08 with both, 1.05 nails only, 1.04 hinges only), 16 nails on a plank box (1.06), a coil of wire binding the head of ten hafted tools (1.06); a bar now makes six coils of wire.
