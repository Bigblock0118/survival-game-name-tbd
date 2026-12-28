# Questions 640 to 644

Raised by lake outflows and waterfalls (2026-12-18, branch `claude/worldgen-outflows`); 640 to 642 answered, 643 and 644 answered by Kyle.
See "Open questions" in `ROADMAP.md` for the rules.

640. **Closed lakes (answered by Block, 2026-12-18: (a) keep closed lakes; replaced by question 2451, 2026-12-23: Block and Kyle agreed that most lakes drain to the sea and a few inland lakes stay closed):** built so that about a third of the lakes have no way out (their basin lies lower than every side neighbour), like real lakes in dry or enclosed basins.
     Options: (a) keep closed lakes; (b) every lake drains somewhere, ending at a sea or the map's edge later; (c) more closed lakes.
     Recommended: (a).
641. **How far an outflow falls (answered by Block, 2026-12-18: lakes step down a block per lake so outflows fall, option (b), built: level 16 at a closed lake, up to 4 higher):** every lake outside the start basin sits at the same level, so an outflow runs level from lake to lake and only its direction says which way it flows; where the lowest saddle is higher than the lake it cuts a gorge (at most 22 m deep, or the lake stays closed).
     Options: (a) keep it; (b) let lakes step down a block or two along each chain, so outflows really fall (lake levels and the ground round them change); (c) (b) plus rapids or a waterfall where an outflow drops.
     Recommended: (a) for now, (b) or (c) with the waterfalls item.
642. **The start lake (answered by Block, 2026-12-18: (a) keep it closed; changed by Kyle, 2026-12-28, on a card: "Yes, and Block agrees", it runs on to the ocean, built in pull request 1083):** built so the start basin's lake neither spills nor takes another lake's water, so the first map's rivers and the start lake stay as they are.
     Options: (a) keep it; (b) let it spill south into the next valley as well.
     Recommended: (a).
643. **How common waterfalls are:** built so about one basin river in four may get one where it comes off high ground, which comes to about one waterfall per 2 km basin (39 in 48 basins for the test seed), with a roar heard from about 110 m.
     Options: (a) keep it; (b) rarer (about one in three basins); (c) more often, also on streams as small cascades.
     Recommended: (a), and tune after a playtest.
     **Answered by Kyle (2026-12-19): (a), keep it** as built, and tune after a playtest.
644. **More waterfall look:** a fall is now a step in the river with white water and a one-block sheet of water standing over its whole face.
     Options: (a) keep it for now; (b) also dig a deeper plunge pool below each fall; (c) (b) plus spray and mist particles at the foot.
     Recommended: (c) later, with the water look work.
     **Answered by Kyle (2026-12-19): (c), a deeper plunge pool below each fall plus spray and mist at its foot,** built later with the water look work.
     Built (2026-12-20, asked for by Kyle, who chose to build it now): `WorldGenerator.plunge_extra` and `FallMist`; save version 39.
