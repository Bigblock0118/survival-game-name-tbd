# Slate roofs

Asked for by Block (2026-12-28): slate is in the ground now (pull request 982), so roofs should give it a proper use in building.
Status: planned, nothing built yet; the design choices are open questions (see below).

## Scope

- A slate roof covering for the roof system that already exists (`Roofs`, `docs/design/beams-and-roofs.md`), so slate lays on rafters, walls and beams, takes extra layers and forms hips and valleys by itself like thatch and bark do.
- Roofing slates cut from the slate slabs that quarrying slate gives (`slate_slab`, `data/items/iron_slate.json`).
- A slate roof piece and ridge cap, their art, field guide page, checks and plan lines.
- Not here: roof tiles of fired clay (a later covering), lead flashing, iron nails for fixing (the iron age comes with the bloomery and forge branches).

## Design (first draft, to be confirmed by Block's answers)

- Roofing slates are split from a slate slab (`slate_slab`) into several thin sheets, in the crafting steps like the whetstone's split.
- A slate roof is thin and hard: the roof pieces and caps reuse the thin bark roof shapes, drawn with a slate tile texture.
- Slate does not burn (a fire spreading over roofs leaves it alone), sheds rain, and lasts; it keeps less heat in than thatch or sod.
- What slate's weight does to the frame is an open question.

## Open questions

Questions in `docs/questions/` for this pull request: how roofing slates are made, and what slate's weight does.
