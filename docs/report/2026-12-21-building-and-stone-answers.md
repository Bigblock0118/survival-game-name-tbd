# Building and stone answers (2026-12-21)

Asked for by Block, who answered the open questions on cards on 2026-12-21.
Branch `claude/project-thread-ei7t0d`, draft pull request.
Questions 1400 to 1404 (`docs/questions/q1400-building-and-stone-answers.md`) hold the numbers chosen along the way.

## What the player sees

- A pole upright carries only light things (question 1143): a hewn beam won't rest on one ("A pole upright is too slight to carry a hewn beam"), sod can't be laid on a roof that rests on one, but walls, doors and rafter poles with boughs, thatch or bark stand on it.
- Moss or daub pressed into a dry stone cell chinks it (question 1145): chinked dry stone keeps more heat in (0.65 against 0.4) and shows moss in its joints, in all six rocks.
- A double door counts as one doorway for the cellar's limit of three (question 1280).
- A path's frayed edge now carries across a half-metre step (question 1221).
- A path that runs north-south turns its trodden, trail and packed textures a quarter (question 1223), so the prints, blades and streaks lie along the way it runs.
  The directional art is not in this branch yet: it waits for Block's look at `previews/trail-direction/`.
- Knapping stones (questions 1040 to 1042): obsidian blades cut 1.25 times faster (butchery, scraping, carving, cutting cord); only flint, chert, quartzite and quartz strike pyrite sparks; river cobbles now include quartzite, and basalt on volcanic fields, as hammerstones.

## How it works

- `light_only` beside `carries` in `data/blocks.json`; `Beams._holds`, `_holds_below` and `Shapes.supported` take a `heavy` flag; `Beams.on_light_bearing` for sod in `Roofs.lay`.
- Six `chinked_dry_stone_<rock>` blocks at the end of `blocks.json`, textures from `early_building_tex.py` in the art generator folder (the plain stones' own drawing with the joints filled), and `cell: true` entries in the `finish` lists of sphagnum and daub, worked by `WallFinishes`.
- `Shelters._note_piece` keys a double door by its lower-numbered leaf.
- `ChunkMesher._near_top` finds a neighbour's top at the same height or half a block up or down; `_edge_code` adds `TURN_CODE` on a path along z, and `blocks.gdshader` turns the sample.
- `ToolDefs.cut_speed` from the edge material's `cut_speed`; `GameAuthority.held_tool` returns it as a third entry, passed to `Crafting.strike_seconds` and `Butchery`.
- `Sparks.strikes_sparks` reads `spark.stones` on the pyrite; `GenPlacement.cobble_stone` picks the cobble's stone.

## Tested

- New step `smoke_building_answers` (70 checks), run alone with `--only`.
- The block shader was compiled and drawn under software GL on a small meadow with paths (previews in the project files).

## Left

- Block's approval of the chinked stone textures and the directional trail textures; then the six trail PNGs go in and the guide picture for trails can be redrawn.
- Questions 1400 to 1404 are open.
