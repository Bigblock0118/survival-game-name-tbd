# Questions 98201 to 98204

Iron ore and slate rock in world generation (asked for by Block, 2026-12-27; pull request 982, `docs/roadmap/iron-ore-and-slate.md`).

98201. **Where slate shows:** where in the world are the shale beds slate instead?
     Options: (a) **winding slate belts**, long bands about 150 to 300 m wide running across the land, with at least one crossing the first map; (b) **under mountain ranges** only, where real slate is made, so it is near the start only where mountains are; (c) **round the granite domes** only, 2 to 7 km out, rare and far.
     Recommended: (a), so slate is findable early and makes hillsides look different, without tying it to where mountains happen to rise.
     **Answered by Block (2026-12-27, on a card): (a) winding slate belts.**

98202. **How iron ore lies in the rock:** what shape do the deposits take?
     Options: (a) **an ironstone bed**, a patchy bed one or two blocks thick of red hematite in the shale or slate, showing as a red stripe on hillsides and cliffs, weathered into brown limonite where it lies within a few blocks of the ground; (b) **veins along faults**, like copper, with limonite where they reach the ground; (c) **both**.
     Recommended: (a), which reads from a distance, follows the folds the beds already have, and keeps iron apart from copper's faults.
     **Answered by Block (2026-12-27, on a card): (a) an ironstone bed.**

98203. **Iron ore before the iron age:** should either ore have a use before the bloomery?
     Options: (a) **hematite grinds into red ochre powder** in the mortar, the same pigment as the ochre seams, and limonite waits for the bloomery; (b) **both wait** for the bloomery, with no use until then.
     Recommended: (a): hematite is red ochre's own mineral, and it gives a reason to dig the ore before iron.
     **Answered by Block (2026-12-27, on a card): (b) both wait for the bloomery.**

98204. **Slate and ironstone numbers:** how wide and how far apart are the belts, and how much ore is there?
     Belts about 150 to 300 m wide and about 1.5 km apart, an eighth of the land (`Geology.BELT_HALF` 0.08, `BELT_FREQ` 0.0003); the bed 10 blocks above the bottom of the beds, one block thick, two where its patch is strong, missing on a bit under half the land (`IRON_FROM`, `IRON_PATCH`, `IRON_THICK`); limonite within 4 blocks of the ground (`LIMONITE_DEPTH`); slate splits off a slab at 0.45 a break (shale 0.3); toughness slate 4.0, hematite 4.5, limonite 2.0; mine spans slate 2.5 m, hematite 2 m, limonite 1 m.
     **As built until a playtest (Block's rule, 2026-12-24).**
