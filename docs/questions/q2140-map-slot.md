# Questions 2140 to 2149: the map slot and maps useful early

Raised by Block's 2026-12-22 ask: "Make maps more useful for early game players, minimap capable maps should go in a designated map slot instead of the off hand and will stay with you when you die."
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

2140. **Does a map kept in the map slot still lose quality when you die?** **Answered by Block, 2026-12-22: yes, keep the death damage** (question 73's rule): a wooden slab there loses its 15 quality for good; bark has no death loss, it only fades (`settings.slot_death_loss` true in `data/maps.json`).
     The other option was: no damage for the map in the map slot.
2141. **A map you pick up or make goes in the empty map slot by itself:** built that way, so a first bark map is a minimap at once.
     Options: (a) **as built** (recommended: the first map is useful without knowing about the slot); (b) only when put there by hand (F, shift-click or a drag).
2142. **Marks the map in the slot makes by itself:** built as "Where I fell" (a new `fell` sign, only the map marks it) when you die and "My camp" when you make camp, one of each per player, only on a page already marked there, not counted against the sign cap.
     Options: (a) **as built** (recommended); (b) only where you fell; (c) neither.
2143. **An old map found at abandoned camps (proposed, not built):** sometimes an abandoned camp holds a worn birch bark map with the land round the camp already marked, a sign at the camp and maybe one at a spring or a cave nearby: a first map without crafting, and a clue to explore.
     Options: (a) **build it** (recommended: an early reason to pick a map up and follow it); (b) not now.
2144. **A first-map hint (proposed, not built):** once a player carries birch bark and a sharp flake and has no map, the next-step hints suggest a bark map ("Birch bark and a flake: you could scratch a map of the land round here").
     Options: (a) **build it** (recommended: cheap, and points new players to the map early); (b) not now.
2145. **Should the map in the slot show on the body?** It isn't drawn now (it was drawn in the left hand from the off-hand): (a) **hang it at the hip like a belt tool** (recommended, needs a small model placement); (b) leave it unseen.
