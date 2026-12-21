# Questions 1220 to 1223: how trails look

Raised by giving trampled paths their own look (asked for by Block, 2026-12-20: "Trampled paths should have a unique texture not the same as just plain dirt the paths made from walking and animal trails need to look more natural in the free world").
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1220. **How strongly trodden grass shows:** answered by Block (2026-12-20, on the preview card): **subtle, as built.**
      Built subtle: grass pressed flat with blades lying down and a little earth showing, so a fresh path is a hint and only a well-used one is plain to see.
      Options: (a) **subtle, as built** (recommended: five passes is quick, so strong trodden patches would mark every few steps around a camp); (b) stronger, with more earth showing, so new paths read sooner.
1221. **Path edges at a half-metre step:** built: only tops at the same height fray into each other, so where a path climbs or drops a 0.5 m step its edge is straight along the step.
      Options: (a) **as built** (recommended: the step's side is a real edge you can see); (b) fray across steps too (the mesher would also look at neighbours half a block up or down).
     **Answered by Block (2026-12-21): (b), path edges also fray across half-metre steps (the mesher looks at neighbours half a block up or down).** Built on branch `claude/project-thread-ei7t0d` (`ChunkMesher._near_top`).
1222. **Frayed edges for other ground:** the same frayed edge could soften where grass meets dug dirt, cut sod, tilled soil, sand or gravel, which still meet in straight block edges.
      Options: (a) **paths only** (recommended: what was asked; dug ground is a player's square cut); (b) also grass beside dug dirt and cut sod; (c) every natural ground top.
     **Answered by Block (2026-12-21): (a), frayed edges for paths only.**
1223. **Should a trail's texture follow its direction?** Built: the trail and packed earth textures have prints and litter pointing every way, so they need no turning; turning the texture along a path would show a seam wherever the path bends.
      Options: (a) **as built** (recommended); (b) turn trail tops along the path's direction and accept seams at bends.
     **Answered by Block (2026-12-21): (b), turn trail tops along the path's direction and accept seams at bends.** Code built on branch `claude/project-thread-ei7t0d` (the mesher marks a top on a path that runs along z and the block shader turns its texture a quarter; question 1404); the directional art (prints, streaks and blades along east-west, `tools/ground/trail_textures.py`) was shown and approved by Block on 2026-12-21 and is in.
