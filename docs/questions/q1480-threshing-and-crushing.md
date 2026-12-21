# Questions 1480 to 1489: threshing, winnowing and crushing

Raised while building Block's threshing and crushing (2026-12-21: "add juicing, threshing and crushing"; design in `docs/design/pounding.md`).
Juicing has its own block, 1495 to 1499.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1480. **How is grain threshed?** Answered by Block (2026-12-21): (a) beat, then winnow.
     Ears are beaten on a hide, mat or packed earth with a stick, giving husked grain and straw; the husked grain is tossed in a basket in the wind, giving clean grain and chaff.
     Built (`Pounding`, threshing floor).
1481. **Does rain spoil grain on a threshing floor?** Built: no, a floor out in the rain is unaffected.
     Options: (a) **not yet** (recommended: wait for the food cleanliness and damp food work); (b) ears and grain left on an open floor in rain get damp and start to spoil, so threshing is done under a roof; (c) only straw gets wet (it then can't line a pit until dry).
      **Answered by Block (2026-12-21, on a card): (a), not yet; wait for the food cleanliness and damp food work.**
1482. **Do hulled grains need dehusking in the mortar?** Built: winnowing gives clean grain from both einkorn and barley.
     Options: (a) **keep it as built** (recommended: two steps are enough for the Stone Age); (b) einkorn and barley keep their husks after winnowing and are pounded lightly in the mortar (or parched by the fire first) before a second winnowing.
      **Answered by Block (2026-12-21, on a card): (a), keep it as built.**
1483. **Should a flail come later?** Built: sticks, clubs, throwing sticks and the wooden mallet beat the ears.
     Options: (a) **a flail (two sticks joined by a thong) after cordage, threshing faster** (recommended); (b) also treading by kept animals on a floor; (c) no flail.
      **Answered by Block (2026-12-21, on a card): (a), a flail (two sticks joined by a thong) after cordage, threshing faster.** Not built yet: needs code, art and a recipe, sent to the coordinator.
1484. **Does a roof or wall stop winnowing wind?** Built: the wind where the floor is (`Wind.at` with its local place), so a sheltered floor gets the place's wind, not the room's.
     Options: (a) **indoors counts as still air** (recommended: room evaluation already knows); (b) keep the outdoor wind everywhere.
      **Answered by Block (2026-12-21, on a card): (a), indoors counts as still air.** Not built yet: needs code (room evaluation already knows), sent to the coordinator.
1485. **How is ore and other bulky stuff crushed?** Answered by Block (2026-12-21): (a) a crushing stone.
     A flat slab set down for pounding with a hammerstone or maul: ore (moved from the recipe; same crush, sort and wash), bones, shells and rubble.
     Built (`Pounding`, crushing stone).
1486. **Can other stones or bare rock be crushing stones?** Built: only the knapped sandstone slab.
     Options: (a) **also a flat granite or basalt slab, which wears slower** (recommended once those slabs exist); (b) also crushing on a flat rock outcrop, with no item; (c) sandstone only.
      **Answered by Block (2026-12-21, on a card): (a), also a flat granite or basalt slab as a crushing stone, which wears slower, once those slabs exist.** Not built yet: waits for those slabs, sent to the coordinator.
1487. **What else is straw for?** Built: pit lining, compost and clay temper.
     Options: (a) **bedding, thatch and daub too** (recommended: it ties threshing to building and beds); (b) animal fodder for kept animals; (c) both.
      **Answered by Block (2026-12-21, on a card): (c), both: straw is also bedding, thatch and daub, and fodder for kept animals.** Not built yet: needs code, sent to the coordinator.
1488. **What comes after the crushing stone and floor?** Built: hand work only, plus the mill hook (`Pounding.work_step`).
     Options: (a) **a saddle quern for flour and a trip hammer or stamp mill on water power** (recommended; the mechanical power thread covers the stamp mill and drum thresher); (b) only powered machines later.
      **Answered by Block (2026-12-21, on a card): (a), a saddle quern for flour, then a trip hammer or stamp mill on water power.** The stamp mill and drum thresher are already built (mechanical power); the saddle quern is not built yet, sent to the coordinator.
1489. **Are the numbers right?** Built: 1 ear threshes into 1 husked grain and 1 straw in 3 work (a stick does 0.8 a swing); 1 husked grain winnows into 1 grain and 1 chaff in 2 work; 4 ore crush in 10 work, a bone in 6, a shell into 2 grit in 2, rubble into gravel in 5; a floor holds 16 portions, the stone 12.
     Options: (a) **keep these starting values** (recommended until a playtest); (b) faster threshing (more ears per swing); (c) slower, so the mill and thresher matter more.
      **Answered by Block (2026-12-21, on a card): (a), keep these starting values until a playtest.**
