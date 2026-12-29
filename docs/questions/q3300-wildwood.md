# Questions 3300 to 3309: the beech and linden wildwood

Nothing here waits on an answer; issue #1228 is closed.

Raised by the wildwood's first draft (`docs/roadmap/wildwood.md`; Kyle started it on 2026-12-23, number 5 on Block's biome list in `docs/roadmap/biomes.md`).
The draft is built to each question's recommended option so it can be seen and played; none of them is decided.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

3300. **What should the lime tree be called in the game?**
      "Lime" already means burnt limestone here (lime putty, lime mortar, lime plaster), so "lime firewood" or "lime log" would read as the mineral.
      Options:
      (a) Linden, with "the lime tree" in its guide text (recommended, and how the draft is built: the data id is `linden`).
      (b) Lime, as the roadmap calls it.
      (c) Lime tree, written out in full everywhere.
      **Answered by Block (2026-12-24, on a card): (a), linden, with "the lime tree" in its guide text.** Not built as a change; the draft already uses the id `linden`.
3301. **How far south should the wildwood begin?**
      It must lie outside the first 1024 m map (Block, question 2502).
      Options:
      (a) About 4 degrees south of the start, some 290 m past the first map's south edge, its edge wandering 90 m either way (recommended, and as built: close enough to find on a first long walk south).
      (b) About 8 degrees south, a little over 1 km past the edge, so it is a real journey.
      (c) Wait for a wetness layer and place it by warmth and rain together (question 2501's layout in full).
      **Answered by Block (2026-12-24, on a card): (a), about 4 degrees south.** As built.
3302. **Which wildwood animals come, and when?** Answered in part by Kyle, 2026-12-23: the aurochs is built now, with the rest of the wildwood's trees (he asked for "all of them" of the jobs put to him: ash, maple, hornbeam, fruit trees and aurochs). The wild cat and raised boar and red deer stocks stay open. The aurochs' own open choices are questions 3442 to 3444.
      Each biome brings only the animals it needs (Block, question 2507); the plan names aurochs (already decided to come) and wild cat, with boar and red deer in numbers.
      Options:
      (a) Aurochs in its own branch next, wild cat later; boar and red deer stocks raised in the wildwood with it (recommended: the aurochs needs a model, herd behaviour and its own danger, too much for the tree branch).
      (b) Aurochs and wild cat both in the next branch.
      (c) No new animals: only more boar and red deer.
3303. **Which of the plan's other trees come next?** Answered by Kyle, 2026-12-23: (b) all three in one pass, and the fruit trees (crab apple and wild cherry) with them. Their mix and the fruit's uses are questions 3440 and 3441.
      The plan lists ash, maple and hornbeam with the beech and linden; fruit trees (wild cherry, crab apple) are question 1462.
      Options:
      (a) Ash first, then the others in one later tree pass (recommended: ash is the tool-handle and spear-shaft wood, so it adds a choice; maple and hornbeam mostly add looks).
      (b) All three in one pass.
      (c) None: beech, linden and the oaks, elms and yews already there are enough.
3304. **What should carpet the wildwood floor in spring?**
      The plan names wild garlic; the game has wild leek (ramps) in damp valleys, which is the same kind of plant.
      Options:
      (a) Let the existing wild leek grow in wide carpets on the wildwood floor in spring (recommended: no new item, and it gives the bare floor a season).
      (b) A new wild garlic (ramsons) plant and item of its own.
      (c) Nothing: the floor stays bare litter.
      **Answered by Block (2026-12-24, on a card): (a), let the existing wild leek grow in wide carpets in spring.** First draft on main (pull request 1121): `ramps` carpets the wildwood's leaf-litter floor in wide, ragged spring patches (`GenPlacement._place_wildwood_ramps`) and dies back from mid summer through winter (`hidden_months` `[4, 11]` in `data/plants.json`; `docs/design/wildwood.md`).
3305. **How should beech nuts be used?**
      The draft has them lying under beeches like acorns, good to eat raw.
      Options:
      (a) Edible raw as built, and pressed for oil in the press in a follow-up (recommended: Block's question 1756 answer was that beech nuts come for oil).
      (b) Mildly upsetting raw in quantity, so they are roasted first, as in real life.
      (c) Edible raw only, no oil.
      **Answered by Block (2026-12-24, on a card): (a), edible raw as built, pressed for oil in a follow-up.** First draft on main (pull request 904): three raw nuts press into lamp oil.
3306. **What grows on the hills inside the wildwood's latitudes?**
      Options:
      (a) Keep the pine and spruce hills as they are (as built; recommended until the northern forests by latitude are designed, so the two are decided together).
      (b) Beech on the hills too, as in the mountains of southern Europe, with conifers only on the highest ground.
      **Answered by Block (2026-12-24, on a card): (a), keep the pine and spruce hills as they are.** As built, until the northern forests are designed.
3307. **Should the leaf litter floor wear into trails and grow back?**
      Trails wear grass and dirt today; the litter block is left out of that, and bare dirt in the wildwood greens over with grass, not litter.
      Options:
      (a) Yes: litter wears to trail earth like grass, and litter creeps back over bare ground under beeches and lindens each autumn (recommended, in a follow-up).
      (b) Leave it: the wildwood floor shows no trails.
      **Answered by Block (2026-12-24, on a card): (a), yes, litter wears into trails and creeps back each autumn.** First draft on main (pull request 766): litter wears to trail earth like grass, and under beeches and lindens bare ground takes litter back each autumn (`docs/design/wildwood.md`).
3308. **Should beech and linden trunks be thicker than question 91's 0.45 m?**
      Old wildwood trees were a metre or more through; the draft keeps them at 0.3 to 0.45 m so felling and timber stay as tuned.
      Options:
      (a) Keep 0.45 m as the most (recommended, as built).
      (b) Let the wildwood's oldest trees reach about 0.6 m, taking longer to fell and giving more timber.
      **Answered by Block (2026-12-24, on a card): (a), keep 0.45 m as the most.** As built.
