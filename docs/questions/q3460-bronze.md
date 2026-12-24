# Questions 3460 to 3469

Raised by the Bronze Age work Block asked for (2026-12-23: "Begin aging bronze to the world and associated recipes tools machines, and mechanics"; plan in `docs/roadmap/later-ages.md`).
Each stays open until Block or Kyle answers it.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3460. **How is tin measured into the copper to make bronze?**
      Copper runs together in 0.5 kg lots and a crucible holds 2.5 kg (question 631), so whole tin ingots alone can only make one part tin to four of copper.
      Options were: (a) **cut a tin ingot into 5 pieces and melt any mix, best near 1 part tin to 9** (recommended); (b) whole ingots only, 1 tin to 4 copper; (c) a bigger 5 kg crucible taking whole ingots at 1 to 9.
      **Answered by Block (2026-12-23): "Tin is best 1:9 either cut or whole ingots, with the ability to make larger crucibles"**, so (a) and (c) together: tin goes in as whole ingots or cut pieces, and a large fireclay crucible holds 5 kg, nine copper ingots and one tin ingot.
      Built in pull request 599.
3461. **Should the share of tin change how good the bronze is?**
      Options were: (a) **yes, best near 10% tin: little tin is barely better than copper, 8 to 12% is best, over 15% hard but brittle; the crucible's inspect text gives the mix** (recommended); (b) no, any tin makes the same bronze.
      **Answered by Block (2026-12-23, on a card): (a).**
      Built in pull request 599 (`data/metal.json` smelting `alloy.q_by_tin`).
3462. **Can a bronze pick break sound granite?**
      The copper pick stops at `max_toughness` 5 (everything but sound granite, which is fire-set first), and a bronze pick is the same item cast in bronze, so for now it stops there too.
      Options were: (a) no: sound granite still needs fire-setting, as Bronze Age miners did; the bronze pick only wears slower (recommended); (b) **yes, a bronze pick breaks sound granite slowly**.
      **Answered by Block (2026-12-23, on a card): (b).**
      Built in pull request 599: the bronze pick reaches `max_toughness` 6 (sound granite and basalt) at half its damage on rock tougher than 5 (`copper_pick` `by_material.bronze.tool`, `Mining.profile` and `damage`), so a cell of sound granite takes about ten swings where cracked rock takes five or fewer.
3463. **How much better should bronze cast than copper?**
      A bronze casting comes out 1.1 times the quality of a copper one from the same melt and mould (`alloy.q_mult`), and its edge wears slower (`ToolDefs.edge_mult`: a knife about 1.6 times, an axe about 1.1 times, since an axe's wear counts copper's toughness too).
      Options were: (a) **keep these first-draft numbers until a playtest** (recommended); (b) a bigger step (1.2 times the quality); (c) quality the same, only the slower wear.
      **Answered by Block (2026-12-23, on a card): (a), keep them until the playtest.**
3464. **What should the metal hammer be and do?** (bronze step 2, `docs/roadmap/later-ages.md`)
      Copper is hammered with a hammerstone now (`ColdWork`, every recipe stage with `work: true`).
      Options: (a) a hammer head cast in a new mould and hafted, better than the hammerstone at every hammering step (fewer blows, better hardened edges); (b) the same hammer, but needed only for the new forging and finer work, the hammerstone staying as it is for the old steps; (c) **both: better at every hammering step and needed for forging and fine work** (recommended).
      **Answered (c): both, better at every hammering step and needed for forging and fine work (decided by Block, 2026-12-23).**
3465. **What is the first forging in the Bronze Age?**
      Options: (a) **hot hammering on a stone anvil: metal heated glowing in a fire and hammered with the metal hammer draws ingots into bars, sheet and wire by hand without going brittle** (recommended: Bronze Age smiths annealed and hot-worked on stone anvils, and it reuses the fire and annealing already built); (b) the metal hammer only improves cold hammering, and hot forging waits for iron; (c) a full forge now (hearth, anvil, heated stock that cools as you work), built for bronze so iron can reuse it.
      **Answered (a): hot hammering on a stone anvil (decided by Block, 2026-12-23).**
3466. **How does whetting bronze edges work?**
      The plan says bronze and iron are whetted with little quality loss, copper cold-hammered and ground (`docs/roadmap/tool-heads-materials-hafting.md`).
      Options: (a) **a sandstone whetstone held in the off hand restores a bronze tool's edge with a small quality loss; copper keeps its anneal-and-hammer re-edge** (recommended); (b) the whetstone sharpens copper and bronze, copper losing more each time; (c) tools are whetted on a sandstone slab set down in the world, with water.
      **Answered (a): a hand whetstone, bronze only; copper keeps its anneal-and-hammer re-edge (decided by Block, 2026-12-23).**
3467. **How does bronze become stock for forging (bars, sheet and wire)?**
      Hot forging (question 3465) draws copper ingots from the shaft furnace into bars, sheet and wire, but bronze is only ever poured into tool moulds, so there are no bronze ingots to forge.
      Bronze stock would also need a crucible to remelt it with its tin kept (a bronze ingot melted again as plain copper would lose its tin).
      Options: (a) **an open ingot mould (stone or clay) that the crucible pours copper or bronze into, with bronze ingots, bars, sheet and wire named and drawn in bronze, and a bronze piece remelting with its tin** (recommended, built with the bronze sickle and saw in step 3); (b) bronze is for cast tools only, and copper stays the metal for bars, sheet and wire; (c) build (a) now, in this step.
      **Answered (a): an ingot mould, with the sickle and saw in step 3 (decided by Block, 2026-12-23).**
3468. **What does the bronze sickle do better than the stone sickle?** (bronze step 3)
      The stone sickle (question 2040) reaps a sweep of stands at once and saves ripe ears.
      Options: (a) **a curved blade cast in a new mould and hafted, reaping a wider sweep each stroke, wearing far slower and whetted keen; bronze only** (recommended); (b) the same sweep, only lasting longer; (c) as (a), and castable in copper too.
      **Answered (a): wider sweep, lasts far longer, bronze only (decided by Block, 2026-12-23).**
3469. **What is the bronze hand saw made from, and what does it do?** (bronze step 3)
      Planks now come from splitting raw timber with a wedge (2 a piece) or the saw mill (4 a piece).
      Options: (a) **cut and toothed from a bronze sheet and hafted; it saws raw timber into 4 planks by hand with no wedge** (recommended); (b) as (a), and it also cuts lying logs into lengths faster than an axe; (c) fine work only: it saws bone, antler and wood for joinery faster, and planks still come from splitting or the mill.
      **Answered (a): cut from sheet, it saws raw timber into 4 planks by hand (decided by Block, 2026-12-23).**
