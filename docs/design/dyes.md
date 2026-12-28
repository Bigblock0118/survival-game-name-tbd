# Stained and dyed cloth (`Dyes`)

Asked for by Block (2026-12-21): straining stains the cloth red or purple, which counts as a dyed cloth (question 1496); berry juice is a cloth dye (questions 1463 and 1497).
Berry juice itself is in `docs/design/juicing.md`.

- A stack carries `dye` (a colour name) and `dye_how` (`stained` or `dyed`).
  Only items with `"dyeable": true` take one: `cloth`, `cloth_tunic`, `cloth_leggings`, `cloth_cloak`, `cloth_blanket`, `cloth_pouch` and `cloth_sack`.
  Stacks with different dyes stay apart (`Inventory.same_kind`), and the name and the inspect line say `[stained red]` or `[dyed purple]` (`Dyes.tag`).
- Dye colours come from the liquid: `"dye": "red"` on `berry_juice` and `"dye": "purple"` on `elderberry_juice` in `data/survival.json` hydration liquids.
  The colours and how far each way takes the cloth's own colour (`strength`: stained 0.45, dyed 0.75) are in `data/survival.json` "dyes" (first-draft numbers).
- Straining (`Juicing.strain`): when the strainer is a dyeable cloth, `Dyes.stain_cloth` stains one cloth from the stack (a plain one first) with the juice's colour, once; a cloth already that colour is left alone.
- Dipping (`Dyes.wants` / `Dyes.dip`, from `PlaceUses` beside the straining line): a dyeable item right-clicked onto a set-down vessel holding a dye juice comes out dyed (one piece of the stack), using `dip_l` (0.05 l); a lidded vessel, too little juice or a piece already dyed that colour refuses.
  `VesselHints.rmb_tub` gives the right-click line.
- Look: `ItemDefs.look_id` returns a key `"<item>~dye:<colour>:<how>"`, which `StoneLooks` already resolves everywhere tool looks do (`VoxelItems` boxes and cells, `BlockTextures.icon`), here as `Dyes.recolour` and `Dyes.icon` (the dye at the cloth's own lightness, mixed in by strength, so shading survives).
  A worn garment names its dye in `Clothing.worn_materials` (`"<fibre>~dye:..."`), and `PlayerModel.cloth_look` dyes the look.
- No new `request_*`: both uses are `request_place` on a vessel entity.
  A dyed stack's keys ride along on the stack, so they sync and save with it.
- Tests: `tests/smoke_dyes.gd` (step `smoke_dyes`).
- First draft on main (pull request 400): berry paint and jam (questions 1463 and 1497).
- Not built: dyes that fade or wash out, dyed thread, other dye plants (questions 1750 to 1752).
