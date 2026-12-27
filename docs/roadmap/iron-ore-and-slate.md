# Iron ore and slate rock

Asked for by Block (2026-12-27), from the short list of the missing blocks research ("these are good additions we can start on now as well"): items 1 and 2, iron ore in the rock (hematite and limonite) and a slate rock band.
Started 2026-12-27 on branch `claude/project-thread-slfx9s`: plan only so far, nothing built.

## Scope

- Iron ore in the rock and slate as a rock, laid down by world generation (`Geology`), with their rubble, half steps, items, art, field guide pages and checks.
- Not here: smelting iron (the bloomery, `later-ages.md`, Stage 5), slate roofs (their own set of shaped roof pieces, a later branch once slate is on main), bog iron (Kyle's fen questions 3105 and 3106, `fen-and-bog.md`), marble and quartzite as rock, hot springs and boulders (their own threads).

## Draft design (a proposal until Block or Kyle answer its questions)

- **Slate:** shale squeezed and baked into a harder, darker rock that splits into thin, even sheets.
  Where slate lies, the shale beds of `Geology` are slate instead; everything else in the beds stays as it is.
  Breaking slate gives slate rubble (dry stone walls, with the moss, clay and limewash finishes the other rocks have); quarrying it splits off slate slabs more often than shale does, laid as paving that makes a hearth like shale paving.
  It has a half block for the half-metre steps.
  Where slate shows is the first open question.
- **Iron ore:** two ores, so the land shows them.
  Hematite is red-grey, hard ironstone; limonite is soft, rusty brown ore where iron-bearing rock lies weathered near the ground (the rusty "iron hat" miners looked for).
  Each has its block, its rubble (collected as the ore item) and a half block.
  Hematite can be ground into red ochre powder, the same pigment as the ochre seams (if Block agrees).
  Nothing smelts either ore until the iron age; the ores are there to be found, mined and stockpiled.
  How the ore lies in the rock is the second open question.
- **New block states:** slate, its rubble, half, paving and four dry stone finishes; hematite and limonite with their rubble and halves: about 14.
  The generator's old limit of 64 ground states is gone (pull request 973), so they can sit anywhere in `data/blocks.json`.
- **Art:** textures, icons and ground looks in the game's 64 x 64 stylised style; a preview goes to Block before any goes in.
- **Save version and generation golden:** this changes what the seed makes, so the branch takes main's next save version and writes `tests/golden/generation.txt` again only just before it is marked ready.
  The hot springs and boulders branches change generation at the same time.

## Open questions

Questions 98201 to 98203 in `docs/questions/q98200-iron-ore-and-slate.md`: where slate shows, how iron ore lies, and whether hematite grinds into ochre.
