# Questions 820 to 829

Raised by stick bundles (Block's playtest, 2026-12-19: "sticks should have less variables so collecting them doesn't clog the inventory").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

820. **How collected sticks stack (answered by Block, 2026-12-19, on a card):** sticks split into a stack for every tree (8) and every state of the wood (4), up to 32 kinds.
     Options were (a) **bundle by dryness**, (b) drop the tree from sticks, (c) only merge dead and seasoned wood.
     Block chose (a): sticks of any tree stack together, one stack each for green, dry and punky wood, and the stack keeps a tally of its sticks so fire and crafting still see each stick's tree and state.

821. **Bundles for other small wood (answered by Block, 2026-12-19: "yes do those too"):** kindling (stacks to 32), firewood (16) and wood scraps (64) split by tree and state the same way sticks did.
     Options were (a) bundle kindling, firewood and wood scraps too, (b) sticks only, (c) choose item by item.
     Block chose (a): all three carry `"bundle": true` in `data/items.json`. Raw timber, planks and poles still stack by tree.

822. **Which stick comes off a bundle first:** built as the front stick's kind first, then the most common kinds, and laying a stick to carve brings the best one for carving (the highest mean suitability over the parts the stick's recipes make) to the front.
     A stick put on the fire, a woodpile or a stage that uses sticks takes the front one.
     Options: (a) **keep it** (recommended: simple and predictable, and carving gets the best wood); (b) fires and woodpiles take the worst stick first, keeping the good ones for crafting; (c) a choice in the inventory of which kind to pull out.
     **Answered by Kyle (2026-12-19): (b), fires and woodpiles take the worst stick first,** keeping the good ones for crafting; laying a stick to carve still brings the best one.
     Built (2026-12-20, asked for by Kyle): `Bundles.worst_to_front`, called by `Fires.add` and `Woodpiles.add`; "worst" is the lowest mean suitability for the parts the item's recipes make, the same measure carving uses for "best".

823. **Punky sticks as their own bundle:** rotten sticks (about 1 in 5 fallen sticks) still take a slot of their own, apart from green and dry.
     Options: (a) **keep them apart** (recommended: they are poor fuel and poor stock, and you can see at a glance to drop them); (b) join them with the green bundle, as "not dry"; (c) stop leaving punky sticks on the ground.
     **Answered by Kyle (2026-12-19): (a), keep them apart.**
