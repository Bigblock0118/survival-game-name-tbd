# Questions 1270 to 1279

Raised by drawing tall grass as scattered tufts (asked for by Block, 2026-12-20: "Tall grass needs to spread more across a block not be so tightly grouped, heights and density should vary to avoid looking copy and pasted", "the placement is too uniform", "We need some more sparse areas, as well as another transition from one block to the next").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.
Question 1193 (in `q1190-grass-spread.md`) belongs with these: whether grass may stand off its block's middle, which needs Kyle.

1270. **What did "another transition from one block to the next" mean?** Built on one reading: grass should carry across block borders instead of one island per block, and step down gradually from tall and thick, through short and thin, to bare ground (`TallGrass.thick_at`, `sparse_soft`, `thin_height`, `thin_width` in `data/plants.json`).
      Options: (a) that reading is right (recommended, as built); (b) it meant the grass blocks themselves: the ground texture should blend from one block to the next under the grass; (c) it meant the change between grass kinds (meadow, fine, tussock, turf), which still change in patches about 26 m wide.
     **Answered by Block (2026-12-21): (a), that reading is right (grass carries across block borders and steps down from tall to bare), as built.**
1271. **How much of the land should be sparse?** Built: sparse stretches about 12 m across over about 30% of the land, where even a thick swath shows single short tufts (`sparse_m`, `sparse_share`, `sparse_keep` 0.2).
      Which blocks carry a stand is unchanged (about 70% of grass blocks, Kyle, question 460), so sparse ground still gives grass when pulled.
      Options: (a) keep (recommended); (b) more and wider, about 45% in stretches 20 m across, for open country with thick grass in islands; (c) less, about 15%, for a fuller meadow.
     **Answered by Block (2026-12-21): (a), keep the sparse share (about 30% in 12 m stretches).**
1272. **How full should thick grass be?** Built: at most 3 tufts on a block, each a half or a third of a clump (`most`, each model's `tufts`), which draws 16% fewer triangles than the whole clumps before.
      Options: (a) keep (recommended while the lag work is going on); (b) up to 4 or 5 smaller tufts for a finer, more even carpet, at about the cost of the whole clumps before; (c) up to 2, sparser and cheaper still.
     **Answered by Block (2026-12-21): (a), keep up to 3 tufts a block.**
1273. **Should thin grass give less when pulled?** Built: every stand gives the same cut grass (3 pulled, 5 cut), whether it is drawn as one short tuft or three tall ones, because only the drawing changed.
      Options: (a) keep one yield (recommended: simple, and what the rules have been); (b) a one-tuft stand gives 1 or 2 and a full one 3 or more, so what you see is what you get, which changes yields Block set in question 22.
     **Answered by Block (2026-12-21): (a), keep one yield per stand (3 pulled, 5 cut).**
1274. **How far should tall grass reach?** Asked for by Block (2026-12-20: "Can we render distant grass more without hurting fps"). Built: 92 m, twice the 46 m of question 890, with the far half drawn as one light tuft a stand; at six measured spots it takes 1,341 draw calls and 7.5 million triangles, against 1,401 and 6.9 million for the tufts at 46 m and 1,654 and 8.3 million for the whole clumps before them. The frame rate on a real graphics card isn't measured: Block's F10 benchmark is the test.
      Options: (a) keep 92 m (recommended until the benchmark says otherwise); (b) make it a Graphics option (grass distance: 46, 70, 92 m), so a weaker card can pull it in; (c) further still, to about 120 m, which needs the ground made that far and about half as many far tufts again.
     **Answered by Block (2026-12-21): (b), make grass distance a Graphics option (46, 70, 92 m), so a weaker card can pull it in; 92 m stays the High default.**
     Built on `claude/project-thread-wobyem` (pull request 357; `GameSettings` `grass_m`, a local option, so each co-op player has their own); what Low and Medium use is question 1386.
1275. **Where should a stand become one distant tuft?** Built: between 30 and 34 m (`LOD_DISTANT_M`), which ends the four-times-coarser level of the performance patch (Kyle, question 1120) there instead of at the old 46 m edge.
      A later hand-over (43 to 47 m) keeps the blockier tufts further out but measured 39% more draw calls and 21% more triangles.
      Options: (a) keep 30 to 34 m (recommended); (b) 43 to 47 m; (c) nearer, about 24 m, dropping the four-times-coarser level, which saves draw calls again but shows the simpler tufts closer.
     **Answered by Block (2026-12-21): (a), keep the distant hand-over at 30 to 34 m.**
