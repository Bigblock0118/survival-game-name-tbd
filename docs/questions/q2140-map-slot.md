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
2143. **An old map found at abandoned camps:** built (on the card's recommended "both", while Block decides): the first camp always has a worn birch bark map by the fire (others 25%), marked round the camp with an "Old camp" sign the first time someone carries it.
     Options: (a) **keep it** (recommended: a first map before any crafting, and a reason to explore); (b) take it out; (c) keep it but only at the first camp, or with another chance.
2144. **A first-map hint:** built the same way: after the first fire, carrying birch bark and a sharp edge but no map, the next-step hints say a bark map can be made and what the map slot does.
     Options: (a) **keep it** (recommended: cheap, and points new players to the map early); (b) take it out.
2145. **Should the map in the slot show on the body?** It isn't drawn now (it was drawn in the left hand from the off-hand): (a) **hang it at the hip like a belt tool** (recommended, needs a small model placement); (b) leave it unseen.
