# Early building materials

Asked for by Block (2026-12-20: "There needs to be some early game building materials that you can build simple structures with").
Block chose all six proposed materials on a card ("All six now, log walls included"), then asked for building uses for sand, gravel and obsidian ("Yes add those").
Everything here is gathered and put up in the first hours with a sharp flake, sticks, poles and hands: no felled tree and no spade.
Open questions 1140 to 1149 (`docs/questions/q1140-early-building.md`).

## Boughs (`Boughs`)

- E on a standing tree or a felled log, with an item whose tool data has `carve` or `chop` in hand, lops one bough (item `boughs`, of the tree's species, green).
- A tree has `per_tree` (6) within reach and grows one back every `regrow_days` (12) game days, counted from the last lop (`e["boughs"]`, `e["boughs_h"]`); a log has `per_log` (4) and none grow back.
  Numbers in `data/items.json` "boughs" "lop".
- E on a tree with grubs, fungus, a hive or a sap tap still does those first; with no blade in hand E describes the tree or log as before.
- Boughs are a roof covering (`roof_cover` "bough", 3 a block, reach 1): block types `bough_roof` and `bough_cap`, insulation 0.3 (thatch is higher).
- A brush wall (recipe `brush_wall`: 2 stakes, 4 sticks, 5 more boughs on the first) is a thick panel (`brush_wall`, facing and inset like other panels), seals its block, insulation 0.25.
  A light roof rests on it (Block, 2026-12-28, on a card): it is `carries` and `light_only` like a pole upright, so boughs, thatch and bark, rafters and a second course of panels stand on it, and a hewn beam run or a sod roof doesn't.
  Three brush walls round a space one block wide with a bough roof laid from outside are a Shelter (`tests/smoke_early_hurdles.gd`); before, brush walls carried nothing and boughs on corner pole uprights can't reach the middle.

## Pole uprights

- Recipe `pole_upright`: a pole trimmed and pointed with a blade.
  Placed, it is block `pole_post`, a thin post.
  It carries only light things (Block, 2026-12-21, question 1143): wall panels, doors and rafter poles with boughs, thatch or bark rest on it, but a hewn beam run can't (`Beams.why_not` says a pole upright is too slight) and sod can't be laid on a roof run that rests on one (`Roofs.lay`, `Beams.on_light_bearing`).
  The rule is `light_only` beside `carries` in `data/blocks.json` (`VoxelDefs.light_only`); the check is made when the beam or sod is put up, so a roof already standing isn't pulled down (question 1402).

## Tamping (`Tamping`)

- Hold LMB with an item that has a `tamp` entry (pole 0.25, raw timber, wooden post and wall log 0.35, tamping rammer 1.0 per swing) on a cell of loose dirt or loose clay: each swing adds its power to the cell's work (work key `tamp`), and at the cell's toughness it becomes packed earth, the same block worn trails make, which doesn't slump.
- The tamping rammer (Block, 2026-12-21, answering question 1144 with "keep the current tamping and work on a purpose-built rammer") packs fastest: 1.0 a swing, 1.0 s a swing, so loose dirt takes 1 swing and loose clay or gravel 2 (Block, question 1360).
  Its `tamp` entry has `patch` 2 (Block, question 1364): a swing packs the aimed cell and its three neighbours on the same level that are loose dirt, clay or gravel (`Tamping.patch`), each taking the swing's power into its own work.
  The neighbours are the ones toward where the look line hit the aimed cell (`target.position`), or into the block when a side face was hit; the host works them out from the swing's target, so co-op needs nothing more.
  The aim outline (`Player._draw_highlight`) shows the whole patch.
  Poles, raw timber, posts and wall logs have no `patch`, so they stay one cell.
  Recipe `tamping_rammer`: 1 raw timber, hewn flat at the foot and carved to a neck, with 2 sticks and 2 cordage lashed across it as handles.
  It is a plain item with a `tamp` entry (no wear, 5 kg; questions 1361 and 1362 answered "keep").
  Questions 1360 to 1364 (`docs/questions/q1360-tamping-rammer.md`), all answered by Block, 2026-12-21.
- Loose or natural gravel tamps into a gravel path (`packed_gravel`), which doesn't slump and walks like a packed trail (`Trails.ground_speed` checks the cell underfoot).
  Sand doesn't tamp.

## Dry stone (`DryStone`)

- C with rubble in hand switches between tipping it and fitting it (`player._fitted`, sent as `fitted` in the place target).
  A rubble item with a `dry_stone` key (granite, limestone, sandstone, shale, basalt, obsidian) fits as that rock's dry stone cell (`dry_stone_<rock>`): it drops to solid ground below like a tipped cell but doesn't slump, and stacks into walls.
- Fitting takes `DryStone.fit_s()` (0.6 s) a cell: `dry_stone.fit_s` in `data/survival.json` (pull request 757, Copilot).
  Dry stone is collected like loose material (hold E, or a spade) and gives the rubble back.
  It can be fitted on a solid submerged inland bed (92402) or on sea flats the tide has left, where it builds a stone tidal weir (`docs/design/tidal-weirs.md`).
- Packed dry stone (Block, 2026-12-21, questions 1145 and 1403; "chinked" was dropped as a name at Block's request, he chose "packed"): 1 sphagnum moss right-clicked onto a dry stone cell presses it into the joints and makes `moss_packed_dry_stone_<rock>`, 1 daub makes `clay_packed_dry_stone_<rock>` (insulation 0.65, obsidian 0.6, against 0.4 and 0.35 for plain dry stone), two blocks with their own textures (`dry_stone_moss_<rock>`, `dry_stone_clay_<rock>`; `dry_stone_packed_tex.py` in the art generator folder).
  It is an entry with `cell: true` in the item's `finish` list, so `WallFinishes` works on the aimed 0.5 m cell instead of the whole piece; packed cells are collected like dry stone and give the rubble back, the moss or daub is lost.
  Raw clay isn't packing: daub (clay worked with chopped grass) is, as for a log wall.
  A save from the first version (`chinked_dry_stone_<rock>`) loads as moss-packed (`BlockRegistry.id_of_saved`).
  The moss is drawn aged, faded straw-brown and grey with only a trace of green, since moss loses its green once placed (Block, 2026-12-21, on the log wall seam preview).
- Fired fireclay bricks are laid the same way, fitted with C, as cells of brick wall, each taking one lime mortar carried (item key `fit_with`; Block, 2026-12-22, question 2031): see `docs/design/kiln-and-lime.md`.

## Daub and packing (`WallFinishes`)

- An item's `finish` list names a block type it goes onto, what that becomes and how many one block takes.
  Daub (recipe `daub`: 2 clay and 4 chopped grass make 2) right-clicked onto a wattle panel, 2 a panel, makes daubed wattle (`daubed_wall`, insulation 0.55 against wattle's 0.2).
- A wall log (recipe `wall_log`, hewn from raw timber) stands as `log_wall` (insulation 0.45); 2 sphagnum pack it as `moss_packed_log_wall`, 1 daub as `clay_packed_log_wall` (both 0.7), two looks for the filled seams (Block, 2026-12-21, question 1772): an aged moss cushion bulging from the seam, or a smoothed band of tan daub with chopped grass in it.
  A save from before the two looks (`chinked_log_wall`) loads as moss-packed (`BlockRegistry.id_of_saved`).
- Lime plaster over daubed wattle or a clay-packed log wall, and limewash over the plaster, are finishes too (Block, 2026-12-22, question 2032): see `docs/design/kiln-and-lime.md`.
- The piece keeps its facing, inset and placed item, so taking it down gives back the wattle panel or wall log; the daub or moss is lost.

## Cob

- Recipe `cob`: 2 clay, 2 sand and 2 chopped grass trodden together make 4 cob (a bulk item).
  Right-clicked down like loose earth, a cob cell (`cob`, insulation 0.6) stands where it is set, so thick walls go up cell by cell.
  It digs like soil and breaks to loose clay.

## Whole wall blocks (`full_block` shape)

- Step 5 of the simpler building plan (Block, 2026-12-22, question 2100 option C; recipes decided by Block, 2026-12-22, question 2109 (a)): three wall blocks placed like any block, one right-click each, with no facing or inset (`docs/roadmap/building-simplification.md`).
- Each is an item that places the shape `full_block` (a box filling the block): it seals and covers, carries what is set or laid on it (so `Roofs.is_wall_top` takes a roof on it), and comes back whole with hold E or taken down.
- `log_block` (insulation 0.55): two wall logs, pegged one on the other; its own faces `log_block` and `log_block_top`, three round bark logs to a block (Block asked for a better face than the log wall's, 2026-12-22; Block chose version a of three, 2026-12-22).
- `wattle_daub_block` (0.65): two wattle panels a hand apart, packed and plastered with four daub; the daub face.
- `mud_brick_block` (0.6): four mud bricks in two courses; faces `mud_brick` and `mud_brick_top`.
- Later whole blocks of the same kind (Block, question 95101 option B, 2026-12-27): `plank_block` (see `planks-stakes-weirs.md`), `stone_block` (0.35; eight rubble of one rock squared with a hammerstone and laid dry, one recipe `stone_block_<rock>` per rock, one output item; face `stone_block`) and `brick_block` (0.55; four fireclay bricks bedded in lime mortar, using the brick wall's faces).
- All three are steps recipes with no tool, so they are made in the hands (`HandAssembly`, hold R): the stock in one hand and a part it uses in the other.
- Mud bricks: recipe `wet_mud_brick` (2 clay, 1 sand, 2 chopped grass make 2) gives greenware with `greenware.dries_into` instead of `fires_into`.
  It dries in the open like unfired clay (rain soaks it, water or a long soaking slumps it back into clay; `Pottery.dry_item`), and when dry `Pottery.dry_stack` retypes it into `mud_brick`.
  It never goes into a pit or a kiln (`Pottery.fires`); `GameData` refuses greenware with neither key.
- A turf wall block is the `sod_block` already cut with a spade (`CUT_SOD`).

## Art

- Block faces: `assets/textures/blocks/` bough, bough_end, brush_wall, pole_side, daub, log_wall, log_wall_top, dry_stone_<rock>, packed_gravel, cob; made by `early_building_tex.py` in the art generator folder; log_wall_moss and log_wall_clay by `log_wall_packed_tex.py` (the same logs as log_wall).
- Icons and ground models: boughs, brush wall, pole upright, daub, cob, wall log, tamping rammer (`rammer_voxel.py`), from `early_building_voxel.py` (exported into `assets/models/voxel_items.json` by `export_voxel_items.py`).
- Whole wall blocks: faces `mud_brick`, `mud_brick_top`, `log_block` and `log_block_top` by `wall_blocks_tex.py` (`LOGS=1` also writes the three log versions); icons and ground models of the wet and dried mud brick and the three blocks by `wall_blocks_voxel.py`.
  Previews `previews/simpler-building/full_block_walls_v1.png` and `log_block_faces_v2.png` (approved by Block, 2026-12-22).
- Previews shown to Block: `previews/log-wall-seams/log_wall_seams_v2.png` (approved 2026-12-21, after v1's green moss was aged at his ask) and `dry_stone_moss_aged_v1.png`, `previews/tamping-rammer/tamping_rammer_v1.png` (the rammer, approved 2026-12-21), `previews/early-building/early_building_v1.png` and `early_building_v2_sand_gravel_obsidian.png` in the project files.

## Not built yet

- Daubed walls and log walls are drawn from their block shapes; `BuildingJoins` doesn't stretch them to posts or fill under roofs as it does wattle and bark panels.
- First draft on branch `codex/building-recovery` (pull request 619): checked block writes before using building stock, a whole-run palette check for multi-block shapes and beams, and refusal of a roof removal when its underlying frame cannot be restored.
- No drying time for daub or cob, no weathering of bough roofs.

## Data checks

- `GameData._validate_item` checks the item keys these systems read, so a renamed block fails at startup instead of making the use do nothing in play (added in the 2026-12-21 bug check): `dry_stone` names a block; each `finish` entry's `onto` and `makes` name blocks and `per_block` is at least 1; `tamp` has `power` and `swing` above 0; `lop` has a `tools` list and `per_tree` of at least 1.
  `bed_rest` (bough beds) is not checked yet.

## The quickest first house (round 3 of simpler building, Block, 2026-12-28)

- A wooden spade cuts `sod_block` (grass) and `dirt_block` (dirt) in about eight seconds each (`ToolDefs.CUT_YIELD`).
  They place like any block and stay where they are put, so a ring two high with a roof over it, and a doorway, is a Solid shelter with no recipe; the guide page `earth_house` says so.
- An item's `place_hint` (sod, dirt and the whole wall blocks) is added to its right-click line: "Place the sod block (a ring two high with a roof on top makes a hut)".
  `PlaceGhost` adds it for shapes and `ItemHints.rmb_place` for the rest.
- A whole wall block aimed at air with nothing below says "needs a wall, a post or solid ground under it. To roof a gap, lay a hewn beam across it first." (`Shapes.plan`).
  If the block could reach, it says how far it reaches instead: "Cut-stone block reaches only 1 m past a wall or post. To roof a wider gap, lay a hewn beam across it first."
- Checks: `tests/smoke_earth_house.gd`.

## Rough parts from gathered materials (Block, question 105601, 2026-12-28)

- The rough log block is three raw timbers laid together in the hands (hold R, no tool).
  It seals, covers and holds a roof, keeps little heat in (0.3), and is drawn as nine stepped round logs so the wall has grooves.
- The brush wall is six boughs laid together in the hands, with no stakes or sticks.
  It still holds a light roof (boughs, thatch or bark).

## Wood on building blocks (Block, 2026-12-28)

- The log block, rough log block, plank block, plank floor and wooden stairs have a `wood` property in `data/blocks.json`: "plain" first, then one value per wood in `data/materials.json`.
  A world saved before it names the type alone, which `BlockRegistry.id_of_saved` reads as the plain state, so old saves load and look as they did.
- `Shapes.place` takes the wood from the stack (`Shapes.wood_of`: its first part's material) and `Shapes.with_wood` picks the state; the stack, with its wood, stays in the block's data and comes back on take-down.
  Generated camps and ruins lay plain pieces.
- Looks are data, in `data/textures/wood_blocks.json`: `wood_colours` (a seasoned plank of each wood) and `wood_looks` groups (plank, hewn log, rough log) that name neutral grain pictures (`tools/items/wood_block_art.py` makes them from the approved art) and a shade per face.
  `BlockTextures._wood_looks` writes a tint per face into the mesh table (stride 9) and `ChunkMesher._col` multiplies it into the vertex colour, so the mesher still reads nothing but its snapshot.
  A rough log's side is the tree's own bark picture (`bark_<wood>`), drawn untinted; hazel and willow have none yet and take a darkened grain.
- The timber house's framed walls have the property too, but their frame is wood and their filling is daub, so a tint would colour both: each wood has its own strip of recoloured tiles (`wood_frame_<wood>.png`, 7 tiles; `tools/items/wood_frame_art.py` finds the frame by the geometry the faces were drawn with and writes `data/textures/wood_frames.json`), drawn untinted (`faces_by_wood`, `strip#tile`).
- Code and data that name one of these blocks look it up by type (`BlockRegistry.type_name`, `state_of`), never `BlockRegistry.id("plank_block")`, which is -1 now that the state is `plank_block[wood=plain]` (the ox cart's road list and `smoke_carts` were changed for this).
- A new wooden block type gets the property and a group; its other states need no change.
- Checks: `tests/smoke_wood_blocks.gd`.

## How far a crafted block reaches (Block, question 114701, 2026-12-28)

- A crafted block that has nothing directly under it still stands when a block that does stand is next to it along the same level, up to a reach in blocks that depends on the material (`data/survival.json` `building.hang_reach`, read by `Shapes.hang_reach`).
  Wood and planks reach two (log, rough log, plank block, plank floor); cut stone, brick, mud brick, wattle and daub and the framed walls reach one.
  The reach is counted through blocks that are there, so a gap that is wider than the reach needs a hewn beam, a post or a wall, and a hanging block does not carry another hanging block past its own reach.
  Earth blocks (sod, dirt) reach two blocks as well (Block, question 105602, 2026-12-29: "Beam past about 3 m", then reach two), but only when they are placed: `Digging.place_block` refuses an earth block over open air with no standing block within two blocks along its row, with the same "reaches only 2 m" line.
  A roof laid from both walls therefore spans up to 4 m clear, and a wider one needs a hewn beam or a post.
  Earth never settles, so an earth roof already laid (an old save) or one whose wall is dug away stays, natural ground is never checked, and a block set on ground, a wall top or another block always passes.
  Water under the cell is left as before (dam walls).
- The same test (`Shapes.supported`) runs when a block is placed and when the blocks under it are taken away (`Shapes.settle`), so a block that lost its holder falls as before.
- Block chose "reach two blocks" and asked that realism stay a main goal beside creative building and freedom, so the numbers differ by material; the per-material numbers are tuning numbers, as built until a playtest (Block's rule, 2026-12-24).
- Checks: `tests/smoke_house_varied.gd`.

## The room is what walls enclose (Block, question 114702, 2026-12-28)

- `Shelters.room_at` does not take in a cell at floor level (or one above) that is not between walls: a line along x or z from it must run under roof to something that seals on both sides (`_between_walls`).
  A porch or an eave outside the walls is therefore not part of the room, and a doorway cell with a wall on each side is, so a house with an overhang is judged by its walls and its doorway.
