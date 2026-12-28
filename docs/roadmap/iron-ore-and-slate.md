# Iron ore and slate rock

Asked for by Block (2026-12-27), from the short list of the missing blocks research ("these are good additions we can start on now as well"): items 1 and 2, iron ore in the rock (hematite and limonite) and a slate rock band.
First draft on main (pull request 982): slate belts, the ironstone bed with hematite and limonite, their blocks, items, art, guide page and checks (save version 97).
Next: iron smelting in the bloomery (pull request 987), bog iron in the fens (its own pull request), slate roofs (pull request 1007, `slate-roofs.md`).

## Scope

- Iron ore in the rock and slate as a rock, laid down by world generation (`Geology`), with their rubble, half steps, items, art, field guide pages and checks.
- Not here: smelting iron (the bloomery, `later-ages.md`, Stage 5), slate roofs (their own set of shaped roof pieces, a later branch once slate is on main), bog iron (Kyle's fen questions 3105 and 3106, `fen-and-bog.md`), marble and quartzite as rock, hot springs and boulders (their own threads).

## Design (Block's answers to questions 98201 to 98203, 2026-12-27)

- **Slate:** shale squeezed and baked into a harder, darker rock that splits into thin, even sheets.
  Where slate lies, the shale beds of `Geology` are slate instead; everything else in the beds stays as it is.
  Breaking slate gives slate rubble (dry stone walls, with the moss, clay and limewash finishes the other rocks have); quarrying it splits off slate slabs more often than shale does, laid as paving that makes a hearth like shale paving.
  It has a half block for the half-metre steps.
  Slate lies in long, winding belts about 150 to 300 m wide, one crossing the first map in every world (Block, question 98201 (a)).
- **Iron ore:** two ores, so the land shows them.
  Hematite is red-grey, hard ironstone; limonite is soft, rusty brown ore where iron-bearing rock lies weathered near the ground (the rusty "iron hat" miners looked for).
  Each has its block, its rubble (collected as the ore item) and a half block.
  Neither ore has a use until the bloomery (Block, question 98203 (b), 2026-12-27); the ores are there to be found, mined and stockpiled.
  The ore lies in an ironstone bed one or two blocks thick in the shale or slate, missing in patches, showing as a red stripe on hillsides; within 4 blocks of the ground it is limonite (Block, question 98202 (a)).
- **New block states:** slate, its rubble, half, paving and four dry stone finishes; hematite and limonite with their rubble and halves: 14.
  The generator's old limit of 64 ground states is gone (pull request 973), so they can sit anywhere in `data/blocks.json`.
- **Art:** textures, icons and ground looks in the game's 64 x 64 stylised style (`tools/ground/iron_slate_textures.py`, `tools/items/iron_slate_art.py`).
  Preview `previews/iron-slate/iron_slate_v1.png` (blocks, a cut through a hill, the items): "art is good for now" (Block, 2026-12-27).
- **Save version and generation golden:** this changes what the seed makes, so the branch took main's next save version, 97, and wrote `tests/golden/generation.txt` again just before it was marked ready.
  The hot springs and boulders branches change generation at the same time.
- **Uses:** the bloomery (its own pull request, 987) smelts both ores; bog iron, from Kyle's fen questions 3105 and 3106, is its own pull request after this one.
- **Numbers as built until a playtest:** belt width and spacing (`BELT_HALF`, `BELT_FREQ`), the bed's height and patches (`IRON_FROM`, `IRON_PATCH`, `IRON_THICK`), `LIMONITE_DEPTH`, the slab chance (0.45), and toughness and mine spans; see question 98204.

## Open questions

Questions 98201 to 98203 in `docs/questions/q98200-iron-ore-and-slate.md`: where slate shows, how iron ore lies, and whether hematite grinds into ochre.
