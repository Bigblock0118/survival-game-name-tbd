# Questions 1180 to 1189: ground crafting look

Raised while fixing how workpieces look on the ground (Block's playtest, 2026-12-20: "many models are missing like hides, scraped hides, chert changes drastically from world model to crafting, knapping and carving are too small"; branch `claude/project-thread-09ztx3`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1180. **How big should knapping and carving pieces be?** Built: a knapping cell is 7 cm and a carving cell 6 cm, so the knapping blank lies 56 cm across (it was 42 cm) and a stick being carved 72 cm long (it was 42 cm).
      A knapping stone lying on the ground is drawn about 31 cm across, so laying it down and choosing what to make still makes it grow, though it now keeps the stone's look.
      Options: (a) keep these sizes (recommended); (b) larger still, about 9 cm cells (a 72 cm knapping piece), easier to hit but further from the stone's size; (c) the size it lies on the ground (about 4 cm cells, smaller than before, which the playtest found too small).
     **Answered by Block (2026-12-21): (a), keep these sizes (7 cm knapping cells, 6 cm carving cells).**
1181. **Should an unchosen stock already show its working size?** Built: a stock laid down with nothing chosen yet is drawn exactly as it lies on the ground, and becomes the larger worked piece once a knapping or carving recipe is chosen; while the pick list highlights a recipe, its outline is drawn at the working size over the smaller stone.
      Options: (a) keep it (recommended: what you laid down is what you see); (b) draw a knapping stone at its working size as soon as it is laid on a work surface.
     **Answered by Block (2026-12-21): (a), keep it: a stock laid down looks as it lies on the ground.**
1182. **Should assembly work show the parts already added?** Built: steps work (hafting, lashing, stitching) shows only its stock, as it lies on the ground.
      Options: (a) also draw each part already taken lying beside the stock (a head beside the haft), as a later polish pass (recommended); (b) leave it.
     **Answered by Block (2026-12-21): (a), draw each part already taken lying beside the stock during assembly, as a later polish pass. NEEDS CODE (+ art check).**
     **Built (2026-12-21): `EntityViews._assembly_parts` draws each part taken (as its ground model) beside the stock, up to six, alternating sides; see "Crafting" in `docs/design/crafting.md`.**
