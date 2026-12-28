# Slate roofs

Asked for by Block (2026-12-28): slate is in the ground now (pull request 982), so roofs should give it a proper use in building.
First draft on branch `claude/project-thread-iv74h8` (pull request 1007): roofing slates, the slate roof piece and ridge cap, art, guide lines and checks.

## Scope

- A slate roof covering for the roof system that already exists (`Roofs`, `docs/design/beams-and-roofs.md`), so slate lays on rafters, walls and beams, takes extra layers and forms hips and valleys by itself like thatch and bark do.
- Roofing slates cut from the slate slabs that quarrying slate gives (`slate_slab`, `data/items/iron_slate.json`).
- Not here: roof tiles of fired clay (a later covering), lead flashing, iron nails for fixing (the iron age comes with the bloomery and forge branches).

## Design (Block's answers to questions 100701 and 100702, 2026-12-28)

- **Making slates:** one slate slab is split along its layers into four thin sheets and each is trimmed square with a hammerstone, nothing else needed, so slate roofs work before the iron age (Block, question 100701 (a); `data/recipes.json` `roofing_slate`).
- **Weight:** a slate roof is no heavier on the frame than thatch or bark; it lays on any frame that holds a roof (Block, question 100702 (a), against the recommendation of stouter rafters).
- **The roof:** `slate_roof` and `slate_cap` use the thin bark roof shapes with a slate tile texture (`slate_roof.png`, courses of slates lapped like real ones); four slates to a block, reach 1 like thatch and bark.
- **Slate does not burn** (it has no entry in `data/fire.json`), sheds rain and lasts, and keeps less heat in than thatch or sod (insulation 0.25; thatch 0.7, bark 0.35); extra layers raise it like any covering.
- **No gaps (Block, 2026-12-28: "the roofs shouldn't have gaps"):** a roof piece on a full wall block carries the wall up to its slab at the eave and the gable ends, for every roof covering (`docs/design/beams-and-roofs.md`).
- **Numbers as built until a playtest:** question 100703.

## Open questions

None open: questions 100701 to 100703 in `docs/questions/q100700-slate-roofs.md` are answered or as built.
