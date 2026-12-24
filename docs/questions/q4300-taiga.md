# Questions 4300 to 4309: the northern mixed forest and the taiga

Raised by building the taiga (`docs/roadmap/taiga.md`), number 4 on Block's ranked biome list, which Kyle asked for on 2026-12-24.
That it is built is Kyle's direction; how each part works below is this branch's suggestion, built so it can be seen and played, and none of it is decided.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4300. **Where should the northern forests begin?**
      As built: the mixed forest from 5 degrees north of the start (about 1 km north of the first map's middle), the taiga from 15 degrees (about 3 km), the numbers from Block's biome list; each edge wanders about 90 m either way and blends over about 60 m (question 2508).
      Options:
      (a) As built (recommended: it is Block's own sketch, and the taiga starts where the yearly mean drops to about 1 °C, as real taiga does).
      (b) Both further north (mixed forest from 8 degrees, taiga from 18), so the start's oak forest reaches further.
      (c) Both nearer (3 and 10 degrees), so the taiga is a shorter walk.
4301. **How should the trees be mixed?**
      As built: in the mixed forest 30% of the oaks, elms and yews give way to spruce, pine or birch at its southern edge, rising to 75% by the taiga's edge; in the taiga every lowland tree is spruce (45%), pine (27%), birch (16%) or larch (12%), and of the pines and spruces of higher ground 15% are larch and 12% birch; no oak, elm or yew grows in the taiga.
      Options:
      (a) As built (recommended: spruce and pine make the wood, birch and larch are met often enough to matter).
      (b) More birch (a quarter of the taiga), as after fires.
      (c) Larch only in the far north (past 20 degrees), as Siberian larch takes over in the coldest taiga.
4302. **Should the taiga have its own forest floor block?**
      As built: no new block: the generator can write only 64 block states and one slot is left, which the fen and bog (pull request 556) may need, so the taiga's floor is grass thinned by the canopy and carpeted with lingonberry, bilberry and reindeer lichen plants.
      Options:
      (a) As built for now (recommended: no clash with the fen and bog over the last slot).
      (b) Take the last slot for a moss and needle floor (`taiga_floor`), like the wildwood's leaf litter.
      (c) First raise the generator's limit of 64 states (a change to `BlockRegistry.IDENTITY_MAX` and the chunk palettes), then add the floor.
4303. **Which plants of the south should keep out of the taiga?**
      As built: wild einkorn and barley, blackberry, elder and ramsons (wild garlic) thin out with the taiga's share and are gone in it (`not_taiga` in `data/plants.json`); hazel, raspberry, nettle and the rest still grow there.
      Options:
      (a) As built (recommended: these are the ones that truly don't grow in boreal forest).
      (b) Also thin them through the mixed forest, so they fade gradually from 5 degrees north.
      (c) Leave every plant where it is.
4304. **What should reindeer lichen be good for?**
      As built: two tufts rub into a tinder bundle (dry Cladonia catches a spark well), and a picked patch takes about 60 game days to grow back.
      Options:
      (a) Tinder only for now (recommended).
      (b) Also a famine food once boiled and leached (as lichens were eaten in hard winters in the north).
      (c) Also winter fodder for kept animals.
4305. **How should the elk behave?**
      As built (the second part, if built as planned): the elk lives in the mixed forest and the taiga, alone or two together, by dawn and dusk; it flees like a red deer, and turns on a hunter who has wounded it.
      Options:
      (a) As planned (recommended: a moose is dangerous when hurt, not before).
      (b) It never fights back.
      (c) It charges anyone who comes close in the rut (autumn), like a bull moose.
4306. **How should the lynx behave?**
      As planned: a shy cat of the taiga and the mixed forest that keeps away from people and flees; its pelt makes the warmest small fur.
      Options:
      (a) As planned (recommended: real lynx avoid people; it is hunted for its fur).
      (b) A predator that takes hares and the odd lamb from a pen, like the wolf's raids.
4307. **What should the capercaillie be?**
      As planned: a big black grouse of the taiga and mixed forest (about twice a grouse's meat and feathers), laying eggs like the grouse, flushing late and close.
      Options:
      (a) As planned (recommended).
      (b) Also the spring lek: cocks displaying and clicking at dawn, a sound that leads a hunter to them.
4308. **Should the taiga change the rest of the wildlife and the trees' size?**
      As built: no; boar and roe deer still live there as in the south, and taiga trees are as tall as the start's.
      Options:
      (a) Thin boar and roe deer out in the taiga, and grow its trees a little shorter toward the far north (recommended: both are true of real taiga; it needs a latitude rule on animal spawns).
      (b) Leave them as they are.
4309. **Should the larch get a baked far view?**
      As built: no: like the wildwood's trees when they were new, larches are drawn from their parts at every distance, which costs more draws in a larch-rich view.
      Options:
      (a) Bake its far views (`tools/trees/bake_built_impostors.gd`) once Kyle has seen it on his graphics card (recommended).
      (b) Leave it drawn from its parts.
