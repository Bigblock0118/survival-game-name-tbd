# Questions 1150 to 1159: plants easy to tell apart

Raised while giving the wild plants looks of their own (asked for by Block, 2026-12-20: "Plants need distinct clear visuals to make them identifiable"; branch `claude/project-thread-ays8ww`).
Answered questions stay, marked answered, so their numbers are never reused.
See "Open questions" in `ROADMAP.md` for the rules.

1150. **Should tall grass give way around a plant?** A plant's own block grows no tall grass, but the grass on the blocks around it is up to 0.9 m tall, so a dandelion, plantain, ramps or young yarrow (0.1 to 0.45 m) can only be seen from a step or two away (preview `plant-looks/meadow_v1.png` in the project files).
     Options: (a) grass on the eight blocks around a plant is drawn shorter and sparser (looks only, the grass is still there to cut); (b) plants also keep grass off the blocks around them (less grass to gather); (c) leave it, finding low plants in long grass is part of foraging.
     Recommended: (a). Open.
     **Answered by Block (2026-12-21): (a), grass on the eight blocks around a low plant is drawn shorter and sparser (looks only; it can still be cut).**
     Built on `claude/project-thread-wobyem` (pull request 357; `give_way` in `data/plants.json`); what counts as a low plant and how strongly the grass gives way are question 1381.
1151. **Should tall grass seed heads change colour?** Full seeding tall grass has straw-yellow heads that look much like ripe wild einkorn and barley a few metres off.
     Options: (a) grass seed heads purple-brown and feathery, as many real meadow grasses are, so ripe grain is the only gold in a meadow; (b) leave them.
     Recommended: (a). Open.
     **Answered by Block (2026-12-21): (a), tall grass seed heads purple-brown and feathery, so ripe grain is the only gold in a meadow. NEEDS ART with preview.**
     **Built (branch `claude/project-thread-3sr0jy`, 2026-12-21):** the seed heads of `grass.tall_grass_meadow` and `_seeded` are purple-brown with feathery side sprays.
1152. **Should the far plant sprites be redrawn from the voxel models?** Past 40 m a plant is still its old painted sprite (now kept from going dark), so a plant changes its look a little as you walk up to it.
     Options: (a) render new sprites from the voxel models, two per stage, so near and far match; (b) leave the painted sprites.
     Recommended: (a). Open.
     **Answered by Block (2026-12-21): (a), render new far sprites from the voxel models, two per stage, so near and far match. NEEDS ART with previews.**
     **Built (branch `claude/project-thread-3sr0jy`, 2026-12-21):** `tools/plants/far_sprites.py` bakes each model to its far sprite; see questions 1420 to 1423.
