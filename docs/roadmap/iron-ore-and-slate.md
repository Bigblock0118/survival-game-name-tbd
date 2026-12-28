# Iron ore and slate rock

Asked for by Block (2026-12-27), from the short list of the missing blocks research ("these are good additions we can start on now as well"): items 1 and 2, iron ore in the rock (hematite and limonite) and a slate rock band.
First draft on main (pull request 982): slate belts, the ironstone bed with hematite and limonite, their blocks, items, art, guide page and checks (save version 97).
Bog iron under the fen's peat: first draft on main (pull request 995).
Next: iron smelting in the bloomery (pull request 987), slate roofs (pull request 1007, `slate-roofs.md`).

## Scope

- Iron ore in the rock and slate as a rock, laid down by world generation (`Geology`), with their rubble, half steps, items, art, field guide pages and checks.
- Bog iron under the fen's peat (its own pull request after 982; section "Bog iron" below).
- Not here: smelting iron (the bloomery, `later-ages.md`, Stage 5), slate roofs (their own set of shaped roof pieces, a later branch once slate is on main), bog oak (Kyle's fen question 3106, `fen-and-bog.md`), marble and quartzite as rock, hot springs and boulders (their own threads).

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
  Both ores take a bronze or iron pick, and no loose lumps of them lie on the ground (Block, question 107101, 2026-12-28; `bronze-landmarks.md`).
- **New block states:** slate, its rubble, half, paving and four dry stone finishes; hematite and limonite with their rubble and halves: 14.
  The generator's old limit of 64 ground states is gone (pull request 973), so they can sit anywhere in `data/blocks.json`.
- **Art:** textures, icons and ground looks in the game's 64 x 64 stylised style (`tools/ground/iron_slate_textures.py`, `tools/items/iron_slate_art.py`).
  Preview `previews/iron-slate/iron_slate_v1.png` (blocks, a cut through a hill, the items): "art is good for now" (Block, 2026-12-27).
- **Save version and generation golden:** this changes what the seed makes, so the branch took main's next save version, 97, and wrote `tests/golden/generation.txt` again just before it was marked ready.
  The hot springs and boulders branches change generation at the same time.
- **Uses:** the bloomery (its own pull request, 987) smelts the ores; bog iron (below) came in its own pull request after this one.
- **Numbers as built until a playtest:** belt width and spacing (`BELT_HALF`, `BELT_FREQ`), the bed's height and patches (`IRON_FROM`, `IRON_PATCH`, `IRON_THICK`), `LIMONITE_DEPTH`, the slab chance (0.45), and toughness and mine spans; see question 98204.

## Bog iron (Block, 2026-12-27)

- Bog iron was Kyle's fen question 3105; Block took chalk, mud and bog iron on while Kyle is away ("we are building them now kyle is waiting on a credit reset to go back to working on this project", 2026-12-27), which answers 3105 (a): the ore is placed now.
- **Its own ore (Block, on a card, 2026-12-27: "Its own bog iron ore"):** a one-block bed under the bare peat of a fen's wet hollows, as its own block and item with their own look, not the rock's limonite; the bloomery gets one more ore.
- In patches (`Fens.IRON_FROM`), a peat hollow is three blocks of peat on one of bog iron (`Fens.IRON_SOIL`); the moor's peat and the raised bog's moss have none.
- Bog iron is a hard, rusted crust that takes a bronze or iron pick (Block, question 107101, 2026-12-28; before that a digging stick or spade), broken into loose bog iron, collected as the `bog_iron_ore` item (0.5 kg, a bulk ore); it has a field guide page ("Bog iron").
- The bloomery (pull request 987) takes it as a leaner charge than limonite, and it roasts in an open fire into roasted bog iron like the other ores (question 98703 (a)).
- Art: `tools/ground/bog_iron_textures.py` and `tools/items/bog_iron_art.py`; preview `previews/bog-iron/bog_iron_v1.png` (the blocks, a dug fen hollow, the item): "looks good" (Block, 2026-12-27); roasted bog iron's icon, preview `previews/bog-iron/roasted_v1.png`: "icons are good" (Block, 2026-12-27).
- Bog oak (question 3106) stays Kyle's.
- Numbers as built until a playtest: question 99501.

## Rebalancing copper, iron and clay (Block, 2026-12-28; pull request 1023)

- Block's playtest remark: "Copper is too rare, iron is too easy to find and clay is too common."
- Built as tuning numbers, no new mechanics (questions 102301 to 102304 in `docs/questions/q102300-rebalance-ores-clay.md`, as built until a playtest):
  - **Copper** is about 2.6 times as common: more ore on fault planes and at the sandstone-shale contact, so more cut faces and more ground lumps.
  - **Iron** is rarer: the ironstone bed lies under fewer patches of land and is thick in fewer of them, bog iron lies under fewer fen hollows, and iron ore lumps on the ground are kept at 30% (hematite) and 40% (limonite) of their old chance, so lumps of iron on the ground are about a tenth as many and far fewer than copper's; Block's check sheet for test build 6 said iron was "way to common" at the slate and iron belt, so the bed's patches were cut to about an eighth of the land.
    Since iron needs bronze (Block, question 107101) no iron lumps lie on the ground at all.
  - **Clay** on the ground is about half as common (banks and pond beds, and cave floors).
- This changes what the seed generates, so the branch takes save version 109 and writes the generation golden again.

## Open questions

Questions 98201 to 98203 in `docs/questions/q98200-iron-ore-and-slate.md`: where slate shows, how iron ore lies, and whether hematite grinds into ochre.
