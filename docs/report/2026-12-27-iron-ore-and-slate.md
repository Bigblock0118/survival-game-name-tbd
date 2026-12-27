# Iron ore and slate rock (pull request 982)

Asked for by Block (2026-12-27), items 1 and 2 of his short list from the missing blocks research.

## What was built

- `Geology` lays slate belts and the ironstone bed: `Geology.noises` gives a third noise, the belt noise, shifted so its zero line passes 250 to 420 m from the start in every world; `Geology.column` returns a `Vector4` whose `w` says whether the column is in a belt and how thick the ironstone bed is there; `Geology.rock` turns shale into slate in a belt, and puts hematite at `IRON_FROM` blocks above the beds' bottom, limonite within `LIMONITE_DEPTH` of the ground.
- 14 new block states (slate, its rubble, half, paving and four dry stone finishes; hematite and limonite ore with their rubble and halves), 4 items (`hematite_ore`, `limonite_ore`, `slate_rubble`, `slate_slab`), 3 materials, textures, icons and ground models, a field guide page (`slate_and_iron_ore`) and three inspect thoughts.
- Slate paving is a hearth like shale paving (`BrickHearths.is_paving`); slate spans 2.5 m unsupported in a mine, hematite 2 m and limonite 1 m.
- Neither ore has a use yet (Block, question 98203 (b)); the bloomery thread (pull request 987) adds them as charges.

## Save version

Generation changes, so this branch takes main's next `SaveSystem.VERSION` and rewrites `tests/golden/generation.txt` just before it is marked ready: the world's shale now holds slate belts and the ironstone bed.

## Checks

`tests/smoke_iron_slate.gd` (a found step): belts in the first map for four seeds and their width, the rock a column gives, slate and both ores in the generated ground and a filled column matching the generator, rubble, slabs, the hearth, half blocks, textures and models.
