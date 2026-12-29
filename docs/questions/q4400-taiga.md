# Questions 4400 to 4409: the northern mixed forest and the taiga

Unanswered questions here are open as issue #1250: answer there.

Raised by building the taiga (`docs/roadmap/taiga.md`), number 4 on Block's ranked biome list, which Kyle asked for on 2026-12-24.
That it is built is Kyle's direction; how each part works below is this branch's suggestion, built so it can be seen and played, and none of it is decided.
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

4400. **Where should the northern forests begin?**
      As built: the mixed forest from 5 degrees north of the start (about 1 km north of the first map's middle), the taiga from 15 degrees (about 3 km), the numbers from Block's biome list; each edge wanders about 90 m either way and blends over about 60 m (question 2508).
      Options:
      (a) As built (recommended: it is Block's own sketch, and the taiga starts where the yearly mean drops to about 1 °C, as real taiga does).
      (b) Both further north (mixed forest from 8 degrees, taiga from 18), so the start's oak forest reaches further.
      (c) Both nearer (3 and 10 degrees), so the taiga is a shorter walk.
      **Answered by Block (2026-12-26, on a card, after the climate bands of question 91000 put the first 10,000 blocks each way in the temperate band, where no biome changes): the taiga in the middle band.**
      The mixed forest is a belt from about 10,000 to 13,000 blocks north of the start (the blend between the temperate and middle bands), and the taiga begins 13,000 blocks north, about 33 minutes' sprint, and runs to the border.
      The other choice on the card was the taiga in the far band (mixed forest from 11,500 blocks, taiga from 41,000, keeping 15 degrees).
      Built in pull request 910: `MIXED_FROM_DEG` 6.2 (10,150 blocks, so its wandering edge stays out of the temperate band) and `TAIGA_FROM_DEG` 10, placed through `WorldGenerator.z_of_latitude`.
4401. **How should the trees be mixed?**
      As built: in the mixed forest 30% of the oaks, elms and yews give way to spruce, pine or birch at its southern edge, rising to 75% by the taiga's edge; in the taiga every lowland tree is spruce (45%), pine (27%), birch (16%) or larch (12%), and of the pines and spruces of higher ground 15% are larch and 12% birch; no oak, elm or yew grows in the taiga.
      Options:
      (a) As built (recommended: spruce and pine make the wood, birch and larch are met often enough to matter).
      (b) More birch (a quarter of the taiga), as after fires.
      (c) Larch only in the far north (past 20 degrees), as Siberian larch takes over in the coldest taiga.
4402. **Should the taiga have its own forest floor block?**
      As built: no new block: the generator can write only 64 block states and one slot is left, which the fen and bog (pull request 556) may need, so the taiga's floor is grass thinned by the canopy and carpeted with lingonberry, bilberry and reindeer lichen plants.
      Options:
      (a) As built for now (recommended: no clash with the fen and bog over the last slot).
      (b) Take the last slot for a moss and needle floor (`taiga_floor`), like the wildwood's leaf litter.
      (c) First raise the generator's limit of 64 states (a change to `BlockRegistry.IDENTITY_MAX` and the chunk palettes), then add the floor.
4403. **Which plants of the south should keep out of the taiga?**
      As built: wild einkorn and barley, blackberry, elder and ramsons (wild garlic) thin out with the taiga's share and are gone in it (`not_taiga` in `data/plants.json`); hazel, raspberry, nettle and the rest still grow there.
      Options:
      (a) As built (recommended: these are the ones that truly don't grow in boreal forest).
      (b) Also thin them through the mixed forest, so they fade gradually from 5 degrees north.
      (c) Leave every plant where it is.
4404. **What should reindeer lichen be good for?**
      As built: two tufts rub into a tinder bundle (dry Cladonia catches a spark well), and a picked patch takes about 60 game days to grow back.
      Options:
      (a) Tinder only for now (recommended).
      (b) Also a famine food once boiled and leached (as lichens were eaten in hard winters in the north).
      (c) Also winter fodder for kept animals.
4405. **How should the elk behave?**
      As built: the elk lives in the mixed forest and the taiga, alone or two together, out from late afternoon to mid morning; it flees like a red deer (from 30 m), and one that is wounded turns on the hunter, goring for 26 health, until it is hit twice more or down to about half its health (150 health, two and a half times a red deer's; `charge_m` 0, so it never charges only for coming near).
      Its carcass gives a hide about twice a red deer's, 26 meat and two antlers; its first-draft sounds are the red deer's pitched down.
      Options:
      (a) As built (recommended: a moose is dangerous when hurt, not before).
      (b) It never fights back.
      (c) It charges anyone who comes close in the rut (autumn), like a bull moose.
4406. **How should the lynx behave?**
      As built: a shy cat of the taiga and the mixed forest, out at night, one at a time, that flees from 20 m; its pelt tans into lynx fur (warmth 92 against the fox's 85), and one lynx fur stands in for two fox furs in a fur cloak; it is in the fur-bearers' stock and trades for about twice a fox's fur.
      Options:
      (a) As built (recommended: real lynx avoid people; it is hunted for its fur).
      (b) A predator that takes hares and the odd lamb from a pen, like the wolf's raids.
4407. **What should the capercaillie be?**
      As built: a big black grouse of the taiga and mixed forest (twice a grouse's meat and feathers, the grouse's model 1.9 times as big with a green breast and pale bill), laying eggs like the grouse, flushing late and close, in the small game stock; its first-draft calls are the grouse's pitched down, at spring dawns.
      Options:
      (a) As built (recommended).
      (b) Also the spring lek: cocks displaying and clicking at dawn, a sound that leads a hunter to them.
4408. **Should the taiga change the rest of the wildlife and the trees' size?**
      As built: no; boar and roe deer still live there as in the south, and taiga trees are as tall as the start's.
      Options:
      (a) Thin boar and roe deer out in the taiga, and grow its trees a little shorter toward the far north (recommended: both are true of real taiga; it needs a latitude rule on animal spawns).
      (b) Leave them as they are.
4409. **Should the larch get a baked far view?**
      As built: no: like the wildwood's trees when they were new, larches are drawn from their parts at every distance, which costs more draws in a larch-rich view.
      Options:
      (a) Bake its far views (`tools/trees/bake_built_impostors.gd`) once Kyle has seen it on his graphics card (recommended).
      (b) Leave it drawn from its parts.
